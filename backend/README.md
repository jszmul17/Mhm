# Walkie backend

Node.js + Fastify. SQLite for persistence (zero-config), LiveKit for audio,
APNs for Push to Talk pushes.

## Run locally

```bash
cd backend
cp .env.example .env
# fill in LIVEKIT_* and APNS_* values
npm install
npm run migrate
npm run dev
```

Server listens on `http://localhost:8080`.

## Endpoints

| Method | Path                               | Auth     | Purpose                                              |
| ------ | ---------------------------------- | -------- | ---------------------------------------------------- |
| GET    | `/health`                          | -        | Health check                                         |
| POST   | `/users`                           | -        | Create user, returns bearer token                    |
| GET    | `/me`                              | bearer   | Resolve current user                                 |
| GET    | `/channels`                        | bearer   | List channels the user has joined                    |
| POST   | `/channels`                        | bearer   | Create a channel (owner becomes member)              |
| POST   | `/channels/join`                   | bearer   | Join a channel by 6-char invite code                 |
| POST   | `/channels/:id/livekit-token`      | bearer   | Mint a LiveKit access token for the channel's room   |
| POST   | `/channels/:id/transmit-start`     | bearer   | Wake all other members via PTT push                  |
| POST   | `/devices/ptt-token`               | bearer   | Register the per-channel PT push token from Apple    |
| POST   | `/devices/apns-token`              | bearer   | Register a regular APNs token (future use)           |

## Why two URLs

- **`baseURL`** (this server): user accounts, channels, PT push fan-out.
- **`LIVEKIT_URL`**: the LiveKit SFU. The phones connect directly to it for
  audio. This server only mints short-lived JWTs for it.

## Deploy

Anywhere that runs Node 20. Easy options: Fly.io, Render, Railway, a $5 VPS.

```bash
npm run build
npm start
```

You'll need:
- A persistent volume for `walkie.sqlite` (or swap to Postgres for prod).
- Outbound HTTP/2 to `api.push.apple.com` (or development host).
- Outbound to your LiveKit endpoint.
