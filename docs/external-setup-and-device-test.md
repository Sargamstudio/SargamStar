# SargamStar: final external setup

The app code and Supabase backend are connected. These steps require account credentials owned by the app owner; never paste secrets into chat or commit them to GitHub.

## 1. Live Party Voice (LiveKit)

The current Party voice client and authenticated token Edge Function are deployed. The function returns a clear configuration error until LiveKit credentials exist.

1. Create a LiveKit Cloud project on the Build plan. LiveKit currently lists Build as $0/month with no credit card required; usage has a hard monthly cap.
2. In the LiveKit project settings, copy the server WebSocket URL, API key, and API secret.
3. In Supabase Dashboard → Project → Edge Functions → Secrets, add:
   - `LIVEKIT_URL`
   - `LIVEKIT_API_KEY`
   - `LIVEKIT_API_SECRET`
4. Restart the app and join a Party Room. Take a mic seat, then unmute. Test with two separate devices/accounts.

Do not expose the API secret in the Flutter app.

## 2. Coin recharge (Razorpay)

The Android profile now calls the deployed `sargam-recharge` Edge Function and uses Razorpay Checkout. The server verifies the payment signature and confirms that Razorpay captured the exact order amount before crediting coins.

1. Create/verify the Razorpay merchant account.
2. Start with **Test Mode** and create Test API keys.
3. In Supabase Dashboard → Project → Edge Functions → Secrets, add:
   - `RAZORPAY_KEY_ID`
   - `RAZORPAY_KEY_SECRET`
4. Build and test the Android app using Razorpay test payment methods.
5. Only after successful test payments and reconciliation should the owner switch the secrets to Live API keys.

The browser preview does not support the native Razorpay checkout in this build. No coins are granted when checkout is cancelled, fails, or cannot be verified. Never add coins manually to imitate a payment.

## 3. Karaoke tracks and lyrics

The visible song names are sample catalogue entries only. They do not contain licensed backing audio or synchronized lyric files. Before publishing real songs, the owner must upload audio tracks and lyric timing data they own or are licensed to distribute. Do not copy commercial recordings or lyrics from third-party services without permission.

The current recording captures microphone audio; the sample catalogue warning in the app explains that a backing track is not loaded. A proper karaoke mix still needs a licensed backing track and synchronized audio mixing.

## 4. Device test checklist

Use Android 8.0/API 26 or newer (the audio-effects engine requires API 26; Android 10 is compatible).

- Install the latest APK from the GitHub Actions artifact.
- Allow microphone permission and record a short test.
- In Voice Editor, apply Studio, Warm, Party, or another preset; play the processed file.
- Save a draft, close/reopen the app, and play it again.
- Sign in and upload a recording; confirm it appears under Profile → Drafts.
- Join the same room from two accounts/devices; check member count, mic seats, chat, and seat release.
- After LiveKit secrets are set, test two-way voice with headphones.
- After Razorpay Test keys are set, complete a test checkout and confirm wallet balance changes only after verification.

Physical device tests cannot be completed by GitHub CI; they must be run on the owner's phone and a second test device/account.
