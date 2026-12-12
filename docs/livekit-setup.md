# SargamStar Live Voice Setup

The Flutter app and Supabase token endpoint are wired for LiveKit. Live voice remains disabled until a LiveKit Cloud project is configured.

## 1. Create a LiveKit project

1. Open https://cloud.livekit.io/ and create a project.
2. Open the project's API keys page.
3. Copy the WebSocket URL, API key, and API secret.

## 2. Add secrets to Supabase

Open the Supabase project dashboard for Sargam studio:

https://supabase.com/dashboard/project/grimmzdwfozmqnnehzqt/functions/secrets

Add these three Edge Function secrets:

- `LIVEKIT_URL` — your LiveKit server URL (usually starts with `wss://`)
- `LIVEKIT_API_KEY` — the LiveKit API key
- `LIVEKIT_API_SECRET` — the LiveKit API secret

Do not put the API secret in Flutter code, GitHub, or a chat message. It must stay in Supabase Edge Function secrets.

## 3. How the app connects

1. A signed-in member joins a SargamStar Party room.
2. The app calls the deployed `livekit-room-token` Edge Function.
3. The function validates the user's Supabase session and room membership.
4. The function creates a short-lived LiveKit token on the server.
5. The Flutter app connects and publishes microphone audio only when the member turns the mic on.

The function requires a valid Supabase JWT. It grants access only to the matching Party room.

## Recording uploads

Finished recordings upload to the private Supabase Storage bucket `recordings`. Metadata is saved in the `recordings` table with visibility set to `private`. The Profile > Drafts section lists cloud recordings and provides signed-URL playback and deletion.

## Important

The code and token endpoint are deployed, but a LiveKit account and the three secrets above are still required before real participants can hear each other. The app does not contain a hard-coded LiveKit API secret.
