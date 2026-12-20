#!/usr/bin/env python3
"""Sargam Star AI lyric alignment worker.

Run on a trusted CPU/GPU host, not in a Supabase Edge Function:
  pip install -r workers/requirements.txt
  SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=... python workers/align_lyrics_worker.py

The worker claims song_catalog rows with sync_status=processing, downloads the
original vocal (or separates vocals with Demucs), forced-aligns the exact supplied
lyrics with WhisperX, extracts a compact PYIN pitch contour, and writes results.
"""
from __future__ import annotations

import logging
import os
import re
import subprocess
import tempfile
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

import librosa
import numpy as np
import whisperx
from supabase import Client, create_client

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))
log = logging.getLogger("sargam-align")
SUPABASE_URL = os.environ["SUPABASE_URL"]
SERVICE_KEY = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
BUCKET = os.getenv("SONG_BUCKET", "song-catalog")
POLL_SECONDS = int(os.getenv("POLL_SECONDS", "12"))
SAMPLE_RATE = 16000
DEVICE = os.getenv("WHISPER_DEVICE", "cuda" if __import__("torch").cuda.is_available() else "cpu")
COMPUTE = os.getenv("WHISPER_COMPUTE_TYPE", "float16" if DEVICE == "cuda" else "int8")
MODEL_NAME = os.getenv("WHISPER_MODEL", "large-v3")
db: Client = create_client(SUPABASE_URL, SERVICE_KEY)


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def clean_lines(text: str) -> list[str]:
    # Existing catalog rows may store LRC text in the legacy lyrics field.
    # Strip timestamp tags before forced-aligning the actual words.
    without_stamps = re.sub(r"\\[\\d{1,2}:\\d{2}(?:[.:]\\d{1,3})?\\]", "", text)
    return [re.sub(r"\\s+", " ", line).strip()
            for line in without_stamps.replace("\\r", "").split("\\n") if line.strip()]

def lrc_stamp(milliseconds: int) -> str:
    centiseconds = max(0, milliseconds) // 10
    return f"[{centiseconds // 6000:02d}:{(centiseconds // 100) % 60:02d}.{centiseconds % 100:02d}]"


def word_key(value: str) -> str:
    return re.sub(r"[^\w']", "", value, flags=re.UNICODE).casefold()


def download_storage(path: str, target: Path) -> None:
    target.write_bytes(db.storage.from_(BUCKET).download(path))


def vocal_source(song: dict[str, Any], workdir: Path) -> Path:
    original_path = song.get("original_audio_path")
    source_path = original_path or song["audio_path"]
    downloaded = workdir / ("original-vocal" if original_path else "karaoke-mix")
    download_storage(source_path, downloaded)
    if original_path:
        return downloaded

    # No separate vocal track: Demucs extracts a vocal stem from the karaoke mix.
    separated = workdir / "demucs-output"
    subprocess.run(
        ["python", "-m", "demucs", "--two-stems=vocals", "-n", "htdemucs",
         "--out", str(separated), str(downloaded)],
        check=True, timeout=7200,
    )
    candidates = list(separated.rglob("vocals.wav"))
    if not candidates:
        raise RuntimeError("Demucs did not produce vocals.wav.")
    return candidates[0]


def align_song(song: dict[str, Any], align_cache: dict[str, Any]) -> tuple[str, list[dict[str, Any]], list[dict[str, Any]]]:
    lines = clean_lines(str(song.get("plain_lyrics") or song.get("lyrics") or ""))
    if not lines:
        raise ValueError("No plain lyrics supplied.")
    with tempfile.TemporaryDirectory(prefix="sargam-star-") as temp:
        vocal_file = vocal_source(song, Path(temp))
        auto_lrc = ""
        line_segments: list[dict[str, Any]] = []
        if lines:
            audio = whisperx.load_audio(str(vocal_file))
            duration = len(audio) / SAMPLE_RATE
            language = (song.get("language") or "Hindi").lower()
            language = {"hindi": "hi", "punjabi": "pa", "bhojpuri": "hi",
                        "marathi": "mr", "tamil": "ta", "telugu": "te",
                        "bengali": "bn"}.get(language, language)
            if language not in align_cache:
                model, metadata = whisperx.load_align_model(language_code=language, device=DEVICE)
                align_cache[language] = (model, metadata)
            align_model, metadata = align_cache[language]

            # Align the uploader's exact lyrics; do not substitute ASR guesses.
            result = whisperx.align(
                [{"start": 0.0, "end": duration, "text": " ".join(lines)}],
                align_model, metadata, audio, DEVICE, return_char_alignments=False,
            )
            words = [word for segment in result.get("segments", [])
                     for word in segment.get("words", [])
                     if word.get("start") is not None and word.get("end") is not None]
            if not words:
                raise RuntimeError("WhisperX returned no aligned words.")

            cursor = 0
            for line in lines:
                expected = [word_key(token) for token in re.findall(r"\\S+", line)]
                first = cursor
                matched = 0
                while cursor < len(words) and matched < len(expected):
                    token = word_key(str(words[cursor].get("word", "")))
                    cursor += 1
                    if token:
                        matched += 1
                selected = words[first:cursor]
                if matched != len(expected) or not selected:
                    raise RuntimeError(f"Could not align every word in lyric line: {line[:80]}")
                line_segments.append({
                    "text": line,
                    "start_ms": int(round(float(selected[0]["start"]) * 1000)),
                    "end_ms": int(round(float(selected[-1]["end"]) * 1000)),
                })

            auto_lrc = "\\n".join(
                f"{lrc_stamp(segment['start_ms'])} {segment['text']}"
                for segment in line_segments
            )

        y, sr = librosa.load(str(vocal_file), sr=SAMPLE_RATE, mono=True)
        f0, voiced, probability = librosa.pyin(
            y, fmin=librosa.note_to_hz("C2"), fmax=librosa.note_to_hz("C7"),
            sr=sr, frame_length=2048, hop_length=512,
        )
        frame_times = librosa.times_like(f0, sr=sr, hop_length=512)
        pitch_map: list[dict[str, Any]] = []
        for frame_index, (seconds, hz, is_voiced, confidence) in enumerate(zip(frame_times, f0, voiced, probability)):
            if frame_index % 3 != 0:
                continue
            if is_voiced and np.isfinite(hz) and confidence >= 0.65:
                pitch_map.append({
                    "t": int(round(float(seconds) * 1000)),
                    "m": int(round(float(librosa.hz_to_midi(hz)))),
                    "c": round(float(confidence), 2),
                })
        if not pitch_map:
            raise RuntimeError("No reliable vocal pitch contour detected.")
        return auto_lrc, pitch_map, line_segments


def claim_next() -> dict[str, Any] | None:
    # Re-queue jobs abandoned by a crashed worker after two hours.
    stale_before = (datetime.now(timezone.utc) - timedelta(hours=2)).isoformat()
    (db.table("song_catalog").update({
        "alignment_started_at": None,
        "alignment_error": "Worker lease expired; queued for retry.",
    }).eq("sync_status", "processing")
      .lt("alignment_started_at", stale_before).execute())
    rows = (db.table("song_catalog").select("*")
            .eq("sync_status", "processing")
            .is_("alignment_started_at", "null")
            .order("created_at").limit(1).execute().data)
    if not rows:
        return None
    song = rows[0]
    claimed = (db.table("song_catalog").update({"alignment_started_at": now_iso()})
               .eq("id", song["id"])
               .eq("sync_status", "processing")
               .is_("alignment_started_at", "null").select("id").execute().data)
    return song if claimed else None


def process_song(song: dict[str, Any], align_cache: dict[str, Any]) -> None:
    song_id = song["id"]
    try:
        auto_lrc, pitch_map, aligned_lyrics = align_song(song, align_cache)
        db.table("song_catalog").update({
            "auto_synced_lrc": auto_lrc,
            "lyrics_lrc": auto_lrc,
            "pitch_map": pitch_map,
            "aligned_lyrics": aligned_lyrics,
            "sync_status": "ready",
            "alignment_error": None,
            "alignment_started_at": None,
            "alignment_updated_at": now_iso(),
        }).eq("id", song_id).execute()
        log.info("Song %s analyzed; %d pitch frames and %d lyric lines", song_id, len(pitch_map), len(aligned_lyrics))
    except Exception as error:
        log.exception("AI alignment failed for song %s", song_id)
        db.table("song_catalog").update({
            "sync_status": "failed",
            "alignment_error": str(error)[:1000],
            "alignment_started_at": None,
            "alignment_updated_at": now_iso(),
        }).eq("id", song_id).execute()


def main() -> None:
    align_cache: dict[str, Any] = {}
    # Hosted CI runners are short-lived. Process a bounded number of songs,
    # then exit cleanly so the scheduled workflow can pick up the next batch.
    max_jobs = max(1, int(os.getenv("MAX_JOBS", "1")))
    completed = 0
    while completed < max_jobs:
        try:
            song = claim_next()
            if not song:
                log.info("No queued vocal alignment jobs.")
                break
            process_song(song, align_cache)
            completed += 1
        except KeyboardInterrupt:
            break
        except Exception:
            log.exception("Worker polling error")
            break
    log.info("CPU worker finished; processed %d job(s).", completed)


if __name__ == "__main__":
    main()
