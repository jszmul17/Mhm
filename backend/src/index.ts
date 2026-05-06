import "dotenv/config";
import Fastify from "fastify";
import cors from "@fastify/cors";
import { registerRoutes } from "./routes/index.js";
import { initDb } from "./db/index.js";

const app = Fastify({ logger: true });
await app.register(cors, { origin: true });

await initDb();
await registerRoutes(app);

const port = Number(process.env.PORT ?? 8080);
app.listen({ port, host: "0.0.0.0" }).catch((err) => {
  app.log.error(err);
  process.exit(1);
});
