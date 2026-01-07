export type Env = {
  LV_KV: KVNamespace;
};

export type Profile = {
  profile_id: string;
  public?: boolean;
  statements: Array<{ topic: string; value: unknown }>;
};

export function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data, null, 2), {
    status,
    headers: { "content-type": "application/json; charset=utf-8" },
  });
}

export function badRequest(msg: string): Response {
  return json({ error: msg }, 400);
}

export function notFound(msg: string): Response {
  return json({ error: msg }, 404);
}

export function tokenKey(token: string): string {
  return `token:${token}`;
}

export function profileKey(profileId: string): string {
  return `profile:${profileId}`;
}

export function randomToken(bytes = 24): string {
  // URL-safe-ish token
  const arr = new Uint8Array(bytes);
  crypto.getRandomValues(arr);
  return btoa(String.fromCharCode(...arr))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}
