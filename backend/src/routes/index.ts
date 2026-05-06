import type { FastifyInstance } from "fastify";
import { usersRoutes } from "./users.js";
import { channelsRoutes } from "./channels.js";
import { devicesRoutes } from "./devices.js";

export async function registerRoutes(app: FastifyInstance) {
  app.get("/health", async () => ({ ok: true }));
  await app.register(usersRoutes);
  await app.register(channelsRoutes);
  await app.register(devicesRoutes);
}
