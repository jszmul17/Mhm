import type { FastifyInstance } from "fastify";
import { nanoid } from "nanoid";
import { db } from "../db/index.js";
import { signToken, userIdFromRequest } from "../auth.js";

export async function usersRoutes(app: FastifyInstance) {
  app.post<{ Body: { displayName: string } }>("/users", async (req, reply) => {
    const displayName = (req.body?.displayName ?? "Anonymous").slice(0, 60);
    const id = nanoid();
    db.prepare(
      "INSERT INTO users (id, display_name, created_at) VALUES (?, ?, ?)"
    ).run(id, displayName, Date.now());
    const token = signToken(id);
    return { id, displayName, token };
  });

  app.get("/me", async (req, reply) => {
    const id = userIdFromRequest(req);
    const row = db
      .prepare("SELECT id, display_name FROM users WHERE id = ?")
      .get(id) as { id: string; display_name: string } | undefined;
    if (!row) return reply.code(404).send({ error: "not found" });
    return { id: row.id, displayName: row.display_name, token: "" };
  });
}
