import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const uuid = (v: unknown) => typeof v === "string" && /^[0-9a-f-]{36}$/i.test(v);
const codes = ["red_rose","heart","golden_mic","lollipop","teddy_bear","rose_bouquet","love_perfume","sports_car","love_yacht","love_ferris_wheel","royal_castle","golden_dragon","galaxy_phoenix"];
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const headers = { ...cors, "Content-Type": "application/json" };
  if (req.method !== "POST") return new Response(JSON.stringify({error:"Method not allowed"}), {status:405,headers});
  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) throw new Error("Sign in is required.");
    const url = Deno.env.get("SUPABASE_URL") ?? "";
    const anon = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!url || !anon || !serviceKey) throw new Error("Server configuration is incomplete.");
    const userClient = createClient(url,anon,{global:{headers:{Authorization:authorization}},auth:{persistSession:false,autoRefreshToken:false}});
    const {data:auth,error:authError}=await userClient.auth.getUser();
    if(authError || !auth.user) throw new Error("Please sign in again.");
    const body=await req.json();
    const roomId=typeof body.room_id==="string" && body.room_id ? body.room_id : null;
    const requestedRecipientId=typeof body.recipient_id==="string" ? body.recipient_id : "";
    const requestedRecipientIds=Array.isArray(body.recipient_ids) ? body.recipient_ids : (requestedRecipientId ? [requestedRecipientId] : []);
    const giftCode=typeof body.gift_code==="string" ? body.gift_code : "";
    const quantity=Number(body.quantity ?? 1);
    const contextType=typeof body.context_type==="string" ? body.context_type : null;
    const contextId=typeof body.context_id==="string" ? body.context_id : null;
    const source=body.source==="baggage" ? "baggage" : "wallet";
    if(roomId && !uuid(roomId)) throw new Error("Invalid room.");
    if(requestedRecipientIds.some((id: unknown)=>!uuid(id))) throw new Error("Invalid recipient.");
    if(roomId && (requestedRecipientIds.length<1 || requestedRecipientIds.length>9)) throw new Error("Choose between 1 and 9 seated recipients.");
    if(!codes.includes(giftCode)) throw new Error("Invalid gift.");
    if(![1,10,66,99,520].includes(quantity)) throw new Error("Invalid gift quantity.");
    if(!roomId && (!contextType || !uuid(contextId))) throw new Error("Song or cover context is required.");
    const admin=createClient(url,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
    const senderId=auth.user.id;
    let recipientId=requestedRecipientId;
    if(roomId){
      const {data:room,error}=await admin.from("party_rooms").select("id,status,host_id").eq("id",roomId).maybeSingle();
      if(error || !room || room.status!=="open") throw new Error("Party room is not available.");
      const {data:members,error:memberError}=await admin.from("party_room_members").select("user_id").eq("room_id",roomId).eq("user_id",senderId);
      const senderIsHost=room.host_id===senderId;
      if(memberError || (!senderIsHost && !members?.length)) throw new Error("You must be in this party room to send a gift.");
      recipientId=requestedRecipientIds[0] ?? room.host_id;
    } else {
      if(!recipientId) throw new Error("Song singer is missing.");
      if(contextType==="direct_message"){
        if(contextId!==recipientId) throw new Error("Invalid direct-message gift recipient.");
        const {data:blocked,error:blockError}=await admin.from("user_blocks").select("blocker_id").or(`and(blocker_id.eq.${senderId},blocked_id.eq.${recipientId}),and(blocker_id.eq.${recipientId},blocked_id.eq.${senderId})`).limit(1);
        if(blockError) throw blockError;
        if(blocked?.length) throw new Error("Messaging is unavailable because one user has blocked the other.");
      } else if(contextType==="moment_post"){
        const {data:post,error}=await admin.from("moment_posts").select("user_id").eq("id",contextId).maybeSingle();
        if(error || !post || post.user_id!==recipientId) throw new Error("This Moment does not belong to the selected singer.");
      } else if(contextType==="reel"){
        const {data:reel,error}=await admin.from("reels").select("creator_id").eq("id",contextId).maybeSingle();
        if(error) throw error;
        if(!reel || reel.creator_id!==recipientId) throw new Error("This Reel does not belong to the selected creator.");
      } else if(contextType==="recording"){
        const {data:recording,error}=await admin.from("recordings").select("user_id").eq("id",contextId).maybeSingle();
        if(error || !recording || recording.user_id!==recipientId) throw new Error("This cover does not belong to the selected singer.");
      } else throw new Error("Unsupported gift destination.");
    }
    const {data,error}=roomId
      ? await admin.rpc(source==="baggage" ? "process_baggage_gift_batch" : "process_virtual_gift_batch",{p_sender:senderId,p_room:roomId,p_gift_code:giftCode,p_quantity:quantity,p_recipients:requestedRecipientIds})
      : contextType==="direct_message"
        ? await admin.rpc("process_direct_message_gift",{p_sender:senderId,p_recipient:recipientId,p_gift_code:giftCode,p_quantity:quantity})
        : await admin.rpc("process_virtual_gift",{
            p_sender:senderId,p_recipient:recipientId,p_room:roomId,p_gift_code:giftCode,
            p_quantity:quantity,p_context_type:contextType,p_context_id:contextId,
          });
    if(error) throw error;

    // Publish a compact, room-wide gift notification after the gift transaction
    // has succeeded. Failure to publish must never reverse or fail a paid gift.
    if (roomId) {
      try {
        const [{data: roomMeta}, {data: senderProfile}] = await Promise.all([
          admin.from("party_rooms").select("room_code,room_name,host_id").eq("id", roomId).maybeSingle(),
          admin.from("profiles").select("display_name,username,avatar_url").eq("id", senderId).maybeSingle(),
        ]);
        const recipientIds = requestedRecipientIds.length ? requestedRecipientIds : (recipientId ? [recipientId] : []);
        const recipientProfiles = recipientIds.length
          ? ((await admin.from("profiles").select("id,display_name,username").in("id", recipientIds)).data ?? [])
          : [];
        const namesById = new Map<string, string>(recipientProfiles.map((p: any) =>
          [p.id, p.display_name || p.username || "Singer"] as [string, string]));
        const receiverNames = recipientIds.map((id: string) => namesById.get(id) ?? "Singer").join(", ");
        const giftMeta: Record<string, {icon: string; price: number}> = {
          red_rose:{icon:"🌹",price:1}, heart:{icon:"💗",price:2}, golden_mic:{icon:"🎤",price:5},
          lollipop:{icon:"🍭",price:10}, teddy_bear:{icon:"🧸",price:50}, rose_bouquet:{icon:"💐",price:99},
          love_perfume:{icon:"🧴",price:199}, sports_car:{icon:"🏎️",price:500}, love_yacht:{icon:"🛥️",price:1000},
          love_ferris_wheel:{icon:"🎡",price:2000}, royal_castle:{icon:"🏰",price:5000},
          golden_dragon:{icon:"🐉",price:8000}, galaxy_phoenix:{icon:"🦅",price:10000},
        };
        const meta = giftMeta[giftCode] ?? {icon:"🎁",price:0};
        await admin.from("party_gift_feed").insert({
          room_id: roomId, room_code: roomMeta?.room_code ?? "",
          room_name: roomMeta?.room_name ?? "Sargam Party", room_host_id: roomMeta?.host_id ?? null,
          sender_id: senderId,
          sender_name: senderProfile?.display_name || senderProfile?.username || "Singer",
          sender_avatar_url: senderProfile?.avatar_url ?? null,
          recipient_ids: recipientIds, receiver_names: receiverNames || "room members",
          gift_code: giftCode, gift_icon: meta.icon, coin_price: meta.price, quantity,
        });
      } catch (feedError) {
        console.error("Global party gift feed publish failed:", feedError);
      }
    }
    return new Response(JSON.stringify(data),{status:200,headers});
  }catch(error){
    return new Response(JSON.stringify({error:error instanceof Error?error.message:"Gift could not be sent."}),{status:400,headers});
  }
});