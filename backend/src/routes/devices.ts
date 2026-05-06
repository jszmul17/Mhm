import type { FastifyInstance } from "fastify";
import { db } from "../db/index.js";
import { userIdFromRequest } from "../auth.js";

export async function devicesRoutes(app: FastifyInstance) {
  app.post<{ Body: { token: string; channelUUID: string } }>(
    "/devices/ptt-token",
    async (req, reply) => {
      const userId = userIdFromRequest(req);
      const { token, channelUUID } = req.body ?? ({} as any);
      if (!token || !channelUUID) {
        return reply.code(400).send({ error: "token and channelUUID required" });
      }
      // Find the channel id for the given channel UUID (UUID is derived from id).
      // Brute force is fine: channel counts per user are small.
      const channels = db
        .prepare(
          `SELECT c.id FROM channels c
           JOIN memberships m ON m.channel_id = c.id
           WHERE m.user_id = ?`
        )
        .all(userId) as { id: string }[];
      const match = channels.find(
        (c) => deriveUuid(c.id).toLowerCase() === channelUUID.toLowerCase()
      );
      if (!match) return reply.code(404).send({ error: "channel not found" });

      db.prepare(
        `INSERT INTO ptt_tokens (user_id, channel_id, token, updated_at)
         VALUES (?, ?, ?, ?)
         ON CONFLICT(user_id, channel_id) DO UPDATE SET token = excluded.token, updated_at = excluded.updated_at`
      ).run(userId, match.id, token, Date.now());
      return {};
    }
  );

  app.post<{ Body: { token: string } }>(
    "/devices/apns-token",
    async (req, reply) => {
      const userId = userIdFromRequest(req);
      const { token } = req.body ?? ({} as any);
      if (!token) return reply.code(400).send({ error: "token required" });
      db.prepare(
        `INSERT INTO apns_tokens (user_id, token, updated_at) VALUES (?, ?, ?)
         ON CONFLICT(user_id) DO UPDATE SET token = excluded.token, updated_at = excluded.updated_at`
      ).run(userId, token, Date.now());
      return {};
    }
  );
}

function deriveUuid(id: string): string {
  if (/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) {
    return id;
  }
  const hash = new Uint8Array(16);
  for (let i = 0; i < id.length; i++) {
    hash[i % 16] ^= id.charCodeAt(i) & 0xff;
  }
  const hex = Array.from(hash, (b) => b.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20, 32)}`;
}
