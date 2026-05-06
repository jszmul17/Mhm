import jwt from "jsonwebtoken";
import type { FastifyRequest } from "fastify";

const SECRET = process.env.JWT_SECRET ?? "dev-secret-change-me";

export function signToken(userId: string): string {
  return jwt.sign({ sub: userId }, SECRET, { expiresIn: "365d" });
}

export function userIdFromRequest(req: FastifyRequest): string {
  const auth = req.headers.authorization ?? "";
  const m = auth.match(/^Bearer (.+)$/);
  if (!m) throw new AuthError("missing bearer token");
  try {
    const decoded = jwt.verify(m[1], SECRET) as { sub: string };
    return decoded.sub;
  } catch {
    throw new AuthError("invalid token");
  }
}

export class AuthError extends Error {
  statusCode = 401;
}
