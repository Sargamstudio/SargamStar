(() => {
  const SUPABASE_URL = 'https://grimmzdwfozmqnnehzqt.supabase.co';
  const SUPABASE_KEY = 'sb_publishable_92XC9o4aIegYM0prpgI8Rw_5P5N6q4y';
  const BUCKET = 'song-catalog';
  const params = new URLSearchParams(location.search);
  const expectedUid = params.get('uid') || '';
  const expectedName = params.get('name') || '';
  const client = window.supabase.createClient(SUPABASE_URL, SUPABASE_KEY, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
  });
  const $ = (id) => document.getElementById(id);
  const setStatus = (id, message, kind = '') => { $(id).textContent = message; $(id).className = 'status ' + kind; };
  const safeName = (name) => name.normalize('NFKD').replace(/[^a-zA-Z0-9._-]+/g, '_').slice(0, 90) || 'upload';
  const pathFor = (uid, file) => uid + '/' + crypto.randomUUID() + '_' + safeName(file.name);
  const encodedPath = (path) => path.split('/').map(encodeURIComponent).join('/');
  let currentUser = null;

  async function refreshIdentity() {
    const { data, error } = await client.auth.getSession();
    if (error) throw error;
    currentUser = data.session?.user || null;
    if (!currentUser) {
      $('identityCard').classList.remove('hide');
      $('uploadCard').classList.add('hide');
      return;
    }
    if (expectedUid && currentUser.id !== expectedUid) {
      $('identityCard').classList.remove('hide');
      $('uploadCard').classList.add('hide');
      setStatus('authStatus', 'This browser is signed into a different Sargam Star account. Sign out and use the account that opened this upload link.', 'error');
      return;
    }
    $('identityCard').classList.add('hide');
    $('uploadCard').classList.remove('hide');
    $('accountLine').textContent = 'Signed in as ' + (expectedName || currentUser.user_metadata?.display_name || currentUser.email || currentUser.phone || currentUser.id);
  }

  $('sendOtp').addEventListener('click', async () => {
    const value = $('identity').value.trim();
    if (!value) return setStatus('authStatus', 'Enter your email or phone number.', 'error');
    $('sendOtp').disabled = true;
    try {
      const options = { shouldCreateUser: false, emailRedirectTo: location.href };
      const result = value.includes('@')
        ? await client.auth.signInWithOtp({ email: value, options })
        : await client.auth.signInWithOtp({ phone: value });
      if (result.error) throw result.error;
      setStatus('authStatus', value.includes('@') ? 'Secure sign-in link sent. Open it in this browser to continue.' : 'OTP sent. Complete phone verification in Supabase Auth.', 'ok');
    } catch (error) {
      setStatus('authStatus', error.message || String(error), 'error');
    } finally { $('sendOtp').disabled = false; }
  });

  $('verifyOtp').addEventListener('click', async () => {
    const phone = $('identity').value.trim();
    const token = $('otpCode').value.trim();
    if (!phone || phone.includes('@') || !token) return setStatus('authStatus', 'Enter the phone number and OTP.', 'error');
    try {
      const { error } = await client.auth.verifyOtp({ phone, token, type: 'sms' });
      if (error) throw error;
      await refreshIdentity();
    } catch (error) { setStatus('authStatus', error.message || String(error), 'error'); }
  });

  $('audio').addEventListener('change', () => {
    const file = $('audio').files[0];
    const preview = $('preview');
    if (!file) { preview.classList.add('hide'); return; }
    preview.src = URL.createObjectURL(file);
    preview.classList.remove('hide');
  });

  function uploadWithProgress(path, file, onProgress) {
    return new Promise((resolve, reject) => {
      const xhr = new XMLHttpRequest();
      xhr.open('POST', SUPABASE_URL + '/storage/v1/object/' + BUCKET + '/' + encodedPath(path));
      xhr.setRequestHeader('apikey', SUPABASE_KEY);
      client.auth.getSession().then(({ data, error }) => {
        if (error || !data.session) return reject(error || new Error('Sign in again.'));
        xhr.setRequestHeader('Authorization', 'Bearer ' + data.session.access_token);
        xhr.setRequestHeader('Content-Type', file.type || 'application/octet-stream');
        xhr.setRequestHeader('x-upsert', 'false');
        xhr.upload.onprogress = (event) => { if (event.lengthComputable) onProgress(event.loaded / event.total); };
        xhr.onload = () => {
          if (xhr.status >= 200 && xhr.status < 300) resolve(path);
          else reject(new Error('Storage upload failed (' + xhr.status + '): ' + xhr.responseText));
        };
        xhr.onerror = () => reject(new Error('Network error while uploading file.'));
        xhr.send(file);
      });
    });
  }

  $('songForm').addEventListener('submit', async (event) => {
    event.preventDefault();
    const submit = $('submit');
    const audio = $('audio').files[0];
    const cover = $('cover').files[0];\n    const originalAudio = $('originalAudio').files[0];\n    const lyrics = $('lyrics').value.replace(/\r\n?/g, '\n').trim();
    if (!audio) return setStatus('uploadStatus', 'Choose a karaoke audio file.', 'error');
    if (audio.size > 100 * 1024 * 1024 || (originalAudio && originalAudio.size > 100 * 1024 * 1024)) return setStatus('uploadStatus', 'Each audio file must be under 100 MB.', 'error');
    submit.disabled = true;
    const uploaded = [];
    try {
      const { data: sessionData } = await client.auth.getSession();
      const user = sessionData.session?.user;
      if (!user || (expectedUid && user.id !== expectedUid)) throw new Error('Sign in with the Sargam Star account that opened this page.');
      currentUser = user;
      const audioPath = pathFor(user.id, audio);
      const coverPath = cover ? pathFor(user.id, cover) : null;\n      const originalAudioPath = originalAudio ? pathFor(user.id, originalAudio) : null;\n      setStatus('uploadStatus', 'Uploading karaoke audio…');
      await uploadWithProgress(audioPath, audio, (fraction) => $('progressBar').style.width = Math.round(fraction * 70) + '%');
      uploaded.push(audioPath);
      if (originalAudio) {\n        setStatus('uploadStatus', 'Uploading original vocal guide…');\n        await uploadWithProgress(originalAudioPath, originalAudio, (fraction) => $('progressBar').style.width = (70 + Math.round(fraction * 12)) + '%');\n        uploaded.push(originalAudioPath);\n      }\n      if (cover) {\n        setStatus('uploadStatus', 'Uploading cover image…');
        await uploadWithProgress(coverPath, cover, (fraction) => $('progressBar').style.width = (70 + Math.round(fraction * 25)) + '%');
        uploaded.push(coverPath);
      } else {
        $('progressBar').style.width = '95%';
      }

      const duration = await new Promise((resolve) => {
        const probe = new Audio();
        probe.preload = 'metadata';
        probe.onloadedmetadata = () => resolve(Math.max(1, Math.round(probe.duration || 1)));
        probe.onerror = () => resolve(1);
        probe.src = URL.createObjectURL(audio);
      });
      const row = {
        title: $('title').value.trim(),
        artist_name: $('artist').value.trim(),
        language: $('language').value,
        category: $('category').value,
        source: 'user_upload',
        uploaded_by: user.id,
        duration_seconds: duration,
        audio_path: audioPath,
        lyrics: lyrics || null,
        lyrics_lrc: null,\n        auto_synced_lrc: null,\n        plain_lyrics: lyrics || null,\n        original_audio_path: originalAudioPath,\n        sync_status: lyrics ? 'processing' : 'pending',\n        pitch_map: [],\n        cover_path: cover ? coverPath : null,
        is_active: true
      };
      setStatus('uploadStatus', 'Publishing song to the shared catalog…');
      const { data, error } = await client.from('song_catalog').insert(row).select('id,title').single();
      if (error) throw error;
      $('progressBar').style.width = '100%';
      setStatus('uploadStatus', 'Published: ' + data.title + '. It will appear in Solo Songbook and Party Room pickers through realtime sync.', 'ok');
      $('songForm').reset();
      $('preview').classList.add('hide');
    } catch (error) {
      if (uploaded.length) await client.storage.from(BUCKET).remove(uploaded).catch(() => {});
      setStatus('uploadStatus', error.message || String(error), 'error');
      $('progressBar').style.width = '0';
    } finally { submit.disabled = false; }
  });

  $('signOut').addEventListener('click', async () => {
    await client.auth.signOut();
    await refreshIdentity();
  });

  client.auth.onAuthStateChange(() => { refreshIdentity().catch((error) => setStatus('authStatus', error.message, 'error')); });
  refreshIdentity().catch((error) => setStatus('authStatus', error.message, 'error'));
})();