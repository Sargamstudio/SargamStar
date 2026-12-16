#!/usr/bin/env python3
"""CPU/GPU worker for Sargam Star lyric alignment.

Run as a long-lived trusted worker (not inside Supabase Edge Functions):
  pip install -r workers/requirements.txt
  SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=... python workers/align_lyrics_worker.py

The worker polls song_catalog rows with sync_status='processing'. WhisperX aligns the
uploader's exact transcript against original vocals. librosa.pyin creates a compact
pitch contour. No estimated evenly-spaced timestamps are generated.
"""
from __future__ import annotations

import json
import logging
import os
import re
import tempfile
import time
from pathlib import Path
from typing import Any

import librosa
import numpy as np
import requests\nimport subprocess\nimport soundfile as sf
import whisperx
from supabase import Client, create_client

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))
log = logging.getLogger("sargam-align")
SUPABASE_URL = os.environ["SUPABASE_URL"]
SERVICE_KEY = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
BUCKET = os.getenv("SONG_BUCKET", "song-catalog")
POLL_SECONDS = int(os.getenv("POLL_SECONDS", "12"))
DEVICE = os.getenv("WHISPER_DEVICE", "cuda" if __import__("torch").cuda.is_available() else "cpu")
COMPUTE = os.getenv("WHISPER_COMPUTE_TYPE", "float16" if DEVICE == "cuda" else "int8")
MODEL_NAME = os.getenv("WHISPER_MODEL", "large-v3")
SAMPLE_RATE = 16000
db: Client = create_client(SUPABASE_URL, SERVICE_KEY)


def clean_lines(text: str) -> list[str]:
    return [re.sub(r"\s+", " ", x).strip() for x in text.replace("\r", "").split("\n") if x.strip()]


def stamp(ms: int) -> str:
    cs = max(0, ms) // 10
    return f"[{cs // 6000:02d}:{(cs // 100) % 60:02d}.{cs % 100:02d}]"


def storage_download(path: str, target: Path) -> None:
    data = db.storage.from_(BUCKET).download(path)
    target.write_bytes(data)


def word_key(s: str) -> str:
    return re.sub(r"[^\w']", "", s, flags=re.UNICODE).casefold()


def align_song(song: dict[str, Any], align_model_cache: dict[str, Any]) -> tuple[str, list[dict[str, Any]]]:
    import torch

    lyrics = str(song.get("plain_lyrics") or song.get("lyrics") or "").strip()
    lines = clean_lines(lyrics)
    if not lines:
        raise ValueError("No plain lyrics were supplied.")
    audio_path = song.get("original_audio_path") or song["audio_path"]
    with tempfile.TemporaryDirectory(prefix="sargam-") as tmp:
        audio_file = Path(tmp) / "source-audio"
        storage_download(audio_path, audio_file)\n        if not has_original:\n            # Separate vocals from the karaoke mix when no original vocal file was supplied.\n            separated_dir = Path(tmp) / "separated"\n            subprocess.run(["python", "-m", "demucs", "--two-stems=vocals", "-n", "htdemucs",\n                            "--out", str(separated_dir), str(audio_file)], check=True, timeout=7200)\n            vocal_candidates = list(separated_dir.rglob("vocals.wav"))\n            if not vocal_candidates:\n                raise RuntimeError("Demucs completed but no vocals.wav stem was produced.")\n            audio_file = vocal_candidates[0]\n        audio = whisperx.load_audio(str(audio_file))\n        duration = len(audio) / SAMPLE_RATE
        language = (song.get("language") or "hi").lower()
        language = {"hindi": "hi", "punjabi": "pa", "bhojpuri": "hi", "marathi": "mr",
                    "tamil": "ta", "telugu": "te", "bengali": "bn"}.get(language, language)
        if language not in align_model_cache:
            model, metadata = whisperx.load_align_model(language_code=language, device=DEVICE)
            align_model_cache[language] = (model, metadata)
        model, metadata = align_model_cache[language]
        # The supplied transcript is authoritative. One full-duration segment
        # lets the acoustic aligner locate words through long instrumental gaps.
        aligned = whisperx.align(
            [{"start": 0.0, "end": duration, "text": " ".join(lines)}],
            model, metadata, audio, DEVICE, return_char_alignments=False,
        )
        words = [w for seg in aligned.get("segments", []) for w in seg.get("words", [])
                 if w.get("start") is not None and w.get("end") is not None]
        if not words:
            raise RuntimeError("Forced aligner returned no timed words.")

        # Map sequential aligned word tokens back onto original line boundaries.
        word_cursor = 0
        line_ranges: list[tuple[int, int, float, float]] = []
        for line in lines:
            tokens = [word_key(x) for x in re.findall(r"[^\s]+", line)]
            first = word_cursor
            matched = 0
            while word_cursor < len(words) and matched < len(tokens):
                if word_key(str(words[word_cursor].get("word", ""))):
                    matched += 1
                word_cursor += 1
            used = words[first:word_cursor]
            if used:
                line_ranges.append((first, word_cursor, float(used[0]["start"]), float(used[-1]["end"])))
        if len(line_ranges) != len(lines):
            raise RuntimeError("Could not align every lyric line; refusing to publish partial timing.")

        lrc_lines = []
        for line, (_, _, start, _) in zip(lines, line_ranges):
            lrc_lines.append(f"{stamp(round(start * 1000))} {line}")
        auto_lrc = "\n".join(lrc_lines)

        # PYIN estimates monophonic vocal fundamental frequency. Keep 10 Hz
        # samples, omit unvoiced frames, and store only compact numeric points.
        y, sr = librosa.load(str(audio_file), sr=SAMPLE_RATE, mono=True)
        f0, voiced, probability = librosa.pyin(
            y, fmin=librosa.note_to_hz("C2"), fmax=librosa.note_to_hz("C7"),
            sr=sr, frame_length=2048, hop_length=512,
        )
        times = librosa.times_like(f0, sr=sr, hop_length=512)
        pitch_map: list[dict[str, Any]] = []
        for t, hz, is_voiced, prob in zip(times, f0, voiced, probability):
            if is_voiced and np.isfinite(hz) and prob >= 0.65:
                midi = int(round(float(librosa.hz_to_midi(hz))))
                pitch_map.append({"t": round(float(t) * 1000), "m": midi,
                                  "c": round(float(prob), 2)})
        if not pitch_map:
            raise RuntimeError("No reliable voiced pitch contour detected.")

        return auto_lrc, pitch_map


def claim_next() -> dict[str, Any] | None:
    rows = (db.table("song_catalog").select("*")
            .eq("sync_status", "processing").is_("alignment_started_at", "null")
            .order("created_at").limit(1).execute().data)
    if not rows:
        return None
    song = rows[0]
    updated = (db.table("song_catalog").update({
        "alignment_started_at": "now()", "sync_status": "processing"
    }).eq("id", song["id"]).is_("alignment_started_at", "null").execute().data)
    return song if updated else None


def process(song: dict[str, Any], cache: dict[str, Any]) -> None:
    song_id = song["id"]
    try:
        auto_lrc, pitch_map = align_song(song, cache)
        db.table("song_catalog").update({
            "auto_synced_lrc": auto_lrc, "lyrics_lrc": auto_lrc,
            "pitch_map": pitch_map, "sync_status": "ready",
            "alignment_error": None, "alignment_started_at": None,\n            "alignment_updated_at": "now()",\n        }).eq("id", song_id).execute()
        log.info("Aligned song %s (%d pitch samples)", song_id, len(pitch_map))
    except Exception as exc:
        log.exception("Alignment failed for %s", song_id)
        db.table("song_catalog").update({
            "sync_status": "failed", "alignment_error": str(exc)[:1000],
            "alignment_started_at": None,\n            "alignment_updated_at": "now()",\n        }).eq("id", song_id).execute()


def main() -> None:
    cache: dict[str, Any] = {}
    while True:
        try:
            song = claim_next()
            if song:
                process(song, cache)
            else:
                time.sleep(POLL_SECONDS)
        except KeyboardInterrupt:
            return
        except Exception:
            log.exception("Worker poll failed")
            time.sleep(POLL_SECONDS)


if __name__ == "__main__":
    main()
