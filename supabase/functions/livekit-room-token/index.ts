import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { AccessToken } from "npm:livekit-server-sdk@2.20.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) throw new Error("Sign in is required.");

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
    const livekitUrl = Deno.env.get("LIVEKIT_URL") ?? "";
    const livekitApiKey = Deno.env.get("LIVEKIT_API_KEY") ?? "";
    const livekitApiSecret = Deno.env.get("LIVEKIT_API_SECRET") ?? "";
    if (!supabaseUrl || !supabaseKey) throw new Error("Supabase Edge Function environment is incomplete.");
    if (!livekitUrl || !livekitApiKey || !livekitApiSecret) {
      return new Response(JSON.stringify({
        error: "Live voice is not configured. Add LIVEKIT_URL, LIVEKIT_API_KEY and LIVEKIT_API_SECRET to Supabase Edge Function secrets.",
      }), { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } });
    }

    const supabase = createClient(supabaseUrl, supabaseKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await supabase.auth.getUser();
    if (authError || !authData.user) throw new Error("Your sign-in session is invalid. Please sign in again.");

    const body = await req.json();
    const roomId = typeof body.room_id === "string" ? body.room_id.trim() : "";
    if (!/^[0-9a-f-]{20,50}$/i.test(roomId)) throw new Error("Invalid party room.");

    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!serviceKey) throw new Error("Voice authorization is not configured.");
    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: room, error: roomError } = await admin
      .from("party_rooms")
      .select("id,status,host_id")
      .eq("id", roomId)
      .maybeSingle();
    if (roomError || !room || room.status !== "open") {
      throw new Error("Party room is not available.");
    }
    const { data: membership, error: membershipError } = await admin
      .from("party_room_members")
      .select("room_id")
      .eq("room_id", roomId)
      .eq("user_id", authData.user.id)
      .maybeSingle();
    if (membershipError || (!membership && room.host_id !== authData.user.id)) {
      throw new Error("Join the party room before connecting voice.");
    }

    const displayName = typeof authData.user.user_metadata?.display_name === "string"
      ? authData.user.user_metadata.display_name.slice(0, 60)
      : "Sargam Singer";
    const roomName = "sargam-" + roomId;
    const accessToken = new AccessToken(livekitApiKey, livekitApiSecret, {
      identity: authData.user.id,
      name: displayName,
      ttl: "10m",
    });
    accessToken.addGrant({
      roomJoin: true,
      room: roomName,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    });
    const participantToken = await accessToken.toJwt();

    return new Response(JSON.stringify({ server_url: livekitUrl, participant_token: participantToken }), {
      status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: error instanceof Error ? error.message : "Could not create voice token." }), {
      status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
