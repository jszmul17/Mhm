import type { FastifyInstance } from "fastify";
import { customAlphabet, nanoid } from "nanoid";
import { db } from "../db/index.js";
import { userIdFromRequest } from "../auth.js";
import { mintLiveKitToken } from "../services/livekit.js";
import { sendPushToTalkPush } from "../services/apns.js";

const code6 = customAlphabet("ABCDEFGHJKLMNPQRSTUVWXYZ23456789", 6);

type ChannelRow = {
  id: string;
  name: string;
  code: string;
  owner_id: string;
  livekit_room: string;
};

const toJson = (c: ChannelRow) => ({
  id: c.id,
  name: c.name,
  code: c.code,
  ownerId: c.owner_id,
  livekitRoom: c.livekit_room,
});

export async function channelsRoutes(app: FastifyInstance) {
  app.get("/channels", async (req) => {
    const userId = userIdFromRequest(req);
    const rows = db
      .prepare(
        `SELECT c.* FROM channels c
         JOIN memberships m ON m.channel_id = c.id
         WHERE m.user_id = ?
         ORDER BY m.joined_at DESC`
      )
      .all(userId) as ChannelRow[];
    return rows.map(toJson);
  });

  app.post<{ Body: { name: string } }>("/channels", async (req, reply) => {
    const userId = userIdFromRequest(req);
    const name = (req.body?.name ?? "").trim().slice(0, 60);
    if (!name) return reply.code(400).send({ error: "name required" });
    const id = nanoid();
    const code = code6();
    const room = `ch_${id}`;
    db.prepare(
      `INSERT INTO channels (id, name, code, owner_id, livekit_room, created_at)
       VALUES (?, ?, ?, ?, ?, ?)`
    ).run(id, name, code, userId, room, Date.now());
    db.prepare(
      `INSERT INTO memberships (user_id, channel_id, joined_at) VALUES (?, ?, ?)`
    ).run(userId, id, Date.now());
    const row = db.prepare("SELECT * FROM channels WHERE id = ?").get(id) as ChannelRow;
    return toJson(row);
  });

  app.post<{ Body: { code: string } }>("/channels/join", async (req, reply) => {
    const userId = userIdFromRequest(req);
    const code = (req.body?.code ?? "").toUpperCase().trim();
    const row = db
      .prepare("SELECT * FROM channels WHERE code = ?")
      .get(code) as ChannelRow | undefined;
    if (!row) return reply.code(404).send({ error: "no channel with that code" });
    db.prepare(
      `INSERT OR IGNORE INTO memberships (user_id, channel_id, joined_at) VALUES (?, ?, ?)`
    ).run(userId, row.id, Date.now());
    return toJson(row);
  });

  app.post<{ Params: { id: string } }>(
    "/channels/:id/livekit-token",
    async (req, reply) => {
      const userId = userIdFromRequest(req);
      const channelId = req.params.id;
      const member = db
        .prepare(
          "SELECT 1 FROM memberships WHERE user_id = ? AND channel_id = ?"
        )
        .get(userId, channelId);
      if (!member) return reply.code(403).send({ error: "not a member" });
      const ch = db
        .prepare("SELECT * FROM channels WHERE id = ?")
        .get(channelId) as ChannelRow | undefined;
      if (!ch) return reply.code(404).send({ error: "no such channel" });
      const user = db
        .prepare("SELECT display_name FROM users WHERE id = ?")
        .get(userId) as { display_name: string };
      const token = await mintLiveKitToken({
        identity: userId,
        name: user.display_name,
        room: ch.livekit_room,
      });
      return { token };
    }
  );

  /**
   * Client calls this just before it begins transmitting. We send an
   * `apns-push-type: pushtotalk` push to every other member of the channel
   * so iOS resurrects their app and they can subscribe to LiveKit before
   * the audio arrives.
   */
  app.post<{ Params: { id: string } }>(
    "/channels/:id/transmit-start",
    async (req, reply) => {
      const userId = userIdFromRequest(req);
      const channelId = req.params.id;
      const ch = db
        .prepare("SELECT * FROM channels WHERE id = ?")
        .get(channelId) as ChannelRow | undefined;
      if (!ch) return reply.code(404).send({ error: "no such channel" });

      const speaker = (
        db
          .prepare("SELECT display_name FROM users WHERE id = ?")
          .get(userId) as { display_name: string }
      ).display_name;

      const tokens = db
        .prepare(
          `SELECT t.token, t.user_id FROM ptt_tokens t
           WHERE t.channel_id = ? AND t.user_id != ?`
        )
        .all(channelId, userId) as { token: string; user_id: string }[];

      // Fire-and-forget; failures are logged but don't block the talker.
      await Promise.allSettled(
        tokens.map((t) =>
          sendPushToTalkPush({
            deviceToken: t.token,
            channelUUID: channelUuidFromId(ch.id),
            speaker,
          })
        )
      );

      return {};
    }
  );
}

/**
 * Mirrors the deterministic UUID derivation the iOS client uses
 * in `Channel.uuid` so server and client agree on the channel UUID.
 */
function channelUuidFromId(id: string): string {
  // Try to parse as a real UUID first.
  if (/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) {
    return id.toLowerCase();
  }
  const hash = new Uint8Array(16);
  for (let i = 0; i < id.length; i++) {
    hash[i % 16] ^= id.charCodeAt(i) & 0xff;
  }
  const hex = Array.from(hash, (b) => b.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20, 32)}`;
}
