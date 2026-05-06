import "dotenv/config";
import { initDb } from "./index.js";

await initDb();
console.log("DB initialized.");
