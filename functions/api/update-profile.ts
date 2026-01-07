import { Env, Profile, badRequest, json, notFound, profileKey, tokenKey } from "./_util";

export const onRequestPost: PagesFunction<Env> = async ({ request, env }) => {
  let body: any;
  try {
    body = await request.json();
  } catch {
    return badRequest("Invalid JSON");
  }

  const token = String(body?.token ?? "").trim();
  if (!token) return badRequest("Missing token");

  const profileId = await env.LV_KV.get(tokenKey(token));
  if (!profileId) return notFound("Unknown token");

  const raw = await env.LV_KV.get(profileKey(profileId));
  if (!raw) return notFound("Profile missing");

  const profile = JSON.parse(raw) as Profile;

  if (typeof body.public === "boolean") {
    profile.public = body.public;
  }
  if (Array.isArray(body.statements)) {
    profile.statements = body.statements.map((s: any) => ({
      topic: String(s?.topic ?? "unknown"),
      value: s?.value ?? null,
    }));
  }

  await env.LV_KV.put(profileKey(profileId), JSON.stringify(profile));
  return json(profile);
};
