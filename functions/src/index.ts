import * as admin from "firebase-admin";
// import * as functions from "firebase-functions";
import * as functions from "firebase-functions/v1";
import { AccessToken, IngressClient, IngressInput } from "livekit-server-sdk";

admin.initializeApp();

function cfg() {
  // Ưu tiên env
  const livekitHost = process.env.LIVEKIT_HOST;
  const livekitWsUrl = process.env.LIVEKIT_WS_URL;
  const apiKey = process.env.LIVEKIT_API_KEY;
  const apiSecret = process.env.LIVEKIT_API_SECRET;

  if (!livekitHost || !livekitWsUrl || !apiKey || !apiSecret) {
    throw new functions.https.HttpsError(
      "failed-precondition",
      "Missing LiveKit env. Please set LIVEKIT_HOST, LIVEKIT_WS_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET"
    );
  }
  return { livekitHost, livekitWsUrl, apiKey, apiSecret };
}

type GetJoinReq = { channelId: string };
type GetJoinResp = { livekitUrl: string; roomName: string; token: string };

export const getLiveKitJoin = functions.https.onCall(
  async (data: GetJoinReq, context: functions.https.CallableContext): Promise<GetJoinResp> => {
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "Login required");
    }

    const { channelId } = data || ({} as GetJoinReq);
    if (!channelId) {
      throw new functions.https.HttpsError("invalid-argument", "channelId required");
    }

    const { livekitWsUrl, apiKey, apiSecret } = cfg();
    const roomName = `channel_${channelId}`;

    const uid = context.auth.uid;
    const at = new AccessToken(apiKey, apiSecret, { identity: uid });
    at.addGrant({ roomJoin: true, room: roomName });

    const token = await at.toJwt();
    return { livekitUrl: livekitWsUrl, roomName, token };
  }
);

type HostStartReq = { channelId: string; songUrl: string; songId?: string | null };
type HostStartResp = { ingressId: string };

export const hostStartSong = functions.https.onCall(
  async (data: HostStartReq, context): Promise<HostStartResp> => {
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "Login required");
    }

    const { channelId, songUrl, songId } = data || ({} as HostStartReq);
    if (!channelId || !songUrl) {
      throw new functions.https.HttpsError("invalid-argument", "channelId & songUrl required");
    }

    const uid = context.auth.uid;
    const roomName = `channel_${channelId}`;

    const chRef = admin.firestore().collection("channels").doc(channelId);
    const chSnap = await chRef.get();
    if (!chSnap.exists) throw new functions.https.HttpsError("not-found", "Channel not found");

    const hostUid = chSnap.get("hostUid");
    if (hostUid !== uid) {
      throw new functions.https.HttpsError("permission-denied", "Only host can start");
    }

    const { livekitHost, apiKey, apiSecret } = cfg();
    const oldIngressId = chSnap.get("ingressId");

    const ingressClient = new IngressClient(livekitHost, apiKey, apiSecret);

    if (oldIngressId) {
      try {
        await ingressClient.deleteIngress(oldIngressId);
      } catch (_) {}
    }

    const ingress = await ingressClient.createIngress(IngressInput.URL_INPUT, {
      name: `channel_${channelId}_${Date.now()}`,
      roomName,
      participantIdentity: `ingress_${channelId}`,
      participantName: "MNect Channel",
      url: songUrl,
    });

    await chRef.set(
      {
        status: "live",
        currentSongId: songId ?? null,
        ingressId: ingress.ingressId,
        startedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    return { ingressId: ingress.ingressId };
  }
);

type EndReq = { channelId: string };
type EndResp = { ok: true };

export const hostEndChannel = functions.https.onCall(
  async (data: EndReq, context): Promise<EndResp> => {
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "Login required");
    }

    const { channelId } = data || ({} as EndReq);
    if (!channelId) {
      throw new functions.https.HttpsError("invalid-argument", "channelId required");
    }

    const uid = context.auth.uid;

    const chRef = admin.firestore().collection("channels").doc(channelId);
    const chSnap = await chRef.get();
    if (!chSnap.exists) throw new functions.https.HttpsError("not-found", "Channel not found");
    if (chSnap.get("hostUid") !== uid) {
      throw new functions.https.HttpsError("permission-denied", "Only host");
    }

    const { livekitHost, apiKey, apiSecret } = cfg();
    const ingressId = chSnap.get("ingressId");

    if (ingressId) {
      const ingressClient = new IngressClient(livekitHost, apiKey, apiSecret);
      try {
        await ingressClient.deleteIngress(ingressId);
      } catch (_) {}
    }

    await chRef.set(
      {
        status: "ended",
        ingressId: admin.firestore.FieldValue.delete(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    return { ok: true };
  }
);
