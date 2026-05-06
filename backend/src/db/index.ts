import Database from "better-sqlite3";

const path = process.env.DATABASE_PATH ?? "./walkie.sqlite";
export const db = new Database(path);
db.pragma("journal_mode = WAL");
db.pragma("foreign_keys = ON");

export async function initDb() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      display_name TEXT NOT NULL,
      created_at INTEGER NOT NULL
    );

    CREATE TABLE IF NOT EXISTS channels (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      code TEXT NOT NULL UNIQUE,
      owner_id TEXT NOT NULL REFERENCES users(id),
      livekit_room TEXT NOT NULL,
      created_at INTEGER NOT NULL
    );

    CREATE TABLE IF NOT EXISTS memberships (
      user_id TEXT NOT NULL REFERENCES users(id),
      channel_id TEXT NOT NULL REFERENCES channels(id),
      joined_at INTEGER NOT NULL,
      PRIMARY KEY (user_id, channel_id)
    );

    -- The PT framework gives the client a *per-channel* push token.
    -- We store one row per (user, channel) so we can fan out talk-start pushes.
    CREATE TABLE IF NOT EXISTS ptt_tokens (
      user_id TEXT NOT NULL REFERENCES users(id),
      channel_id TEXT NOT NULL REFERENCES channels(id),
      token TEXT NOT NULL,
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (user_id, channel_id)
    );

    CREATE TABLE IF NOT EXISTS apns_tokens (
      user_id TEXT PRIMARY KEY REFERENCES users(id),
      token TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    );
  `);
}
