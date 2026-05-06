import { readFileSync } from "node:fs";
import { connect, ClientHttp2Session } from "node:http2";
import jwt from "jsonwebtoken";

/**
 * Minimal APNs sender for `apns-push-type: pushtotalk` pushes.
 *
 * The PushToTalk framework requires:
 *   - apns-push-type: pushtotalk
 *   - apns-topic: <bundle-id>.voip-ptt
 *   - apns-priority: 10
 *   - apns-expiration: 0
 *
 * We use token-based auth with an ES256 JWT signed by the APNs auth key
 * (downloaded as a .p8 from Apple Developer → Keys).
 */

let session: ClientHttp2Session | undefined;
let cachedJwt: { token: string; issuedAt: number } | undefined;

function apnsHost(): string {
  return process.env.APNS_ENVIRONMENT === "production"
    ? "https://api.push.apple.com"
    : "https://api.development.push.apple.com";
}

function bearerJwt(): string {
  const now = Math.floor(Date.now() / 1000);
  // APNs JWTs must be refreshed at most every 60 minutes; refresh every 50.
  if (cachedJwt && now - cachedJwt.issuedAt < 50 * 60) return cachedJwt.token;
  const keyId = required("APNS_KEY_ID");
  const teamId = required("APNS_TEAM_ID");
  const keyPath = required("APNS_KEY_PATH");
  const key = readFileSync(keyPath, "utf8");
  const token = jwt.sign({ iss: teamId, iat: now }, key, {
    algorithm: "ES256",
    keyid: keyId,
  });
  cachedJwt = { token, issuedAt: now };
  return token;
}

function getSession(): ClientHttp2Session {
  if (session && !session.closed) return session;
  session = connect(apnsHost());
  session.on("error", (err) => {
    console.error("APNs http2 error:", err);
  });
  session.on("close", () => {
    session = undefined;
  });
  return session;
}

export async function sendPushToTalkPush(opts: {
  deviceToken: string;
  channelUUID: string;
  speaker: string;
}): Promise<void> {
  const bundleId = required("APNS_BUNDLE_ID");
  const payload = JSON.stringify({
    speaker: opts.speaker,
    channelUUID: opts.channelUUID,
    timestamp: Date.now(),
  });

  const headers = {
    ":method": "POST",
    ":path": `/3/device/${opts.deviceToken}`,
    "apns-push-type": "pushtotalk",
    "apns-topic": `${bundleId}.voip-ptt`,
    "apns-priority": "10",
    "apns-expiration": "0",
    authorization: `bearer ${bearerJwt()}`,
    "content-type": "application/json",
    "content-length": Buffer.byteLength(payload).toString(),
  };

  const session = getSession();
  await new Promise<void>((resolve, reject) => {
    const req = session.request(headers);
    let status = 0;
    let body = "";
    req.on("response", (h) => {
      status = Number(h[":status"] ?? 0);
    });
    req.setEncoding("utf8");
    req.on("data", (chunk) => (body += chunk));
    req.on("end", () => {
      if (status >= 200 && status < 300) resolve();
      else reject(new Error(`APNs ${status}: ${body}`));
    });
    req.on("error", reject);
    req.write(payload);
    req.end();
  });
}

function required(name: string): string {
  const v = process.env[name];
  if (!v) throw new Error(`${name} not set`);
  return v;
}
