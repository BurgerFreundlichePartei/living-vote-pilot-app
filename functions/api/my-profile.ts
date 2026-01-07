import { Env, json, notFound, profileKey, tokenKey } from "./_util";

export const onRequestGet: PagesFunction<Env> = async ({ request, env }) => {
  const url = new URL(request.url);
  const token = url.searchParams.get("token")?.trim();
  if (!token) return notFound("Missing token");

  const profileId = await env.LV_KV.get(tokenKey(token));
  if (!profileId) return notFound("Unknown token");

  const raw = await env.LV_KV.get(profileKey(profileId));
  if (!raw) return notFound("Profile missing");

  return json(JSON.parse(raw));
};
