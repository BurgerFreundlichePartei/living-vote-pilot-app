import { Env, Profile, json, profileKey, randomToken, tokenKey } from "./_util";

export const onRequestPost: PagesFunction<Env> = async ({ env }) => {
  const token = randomToken(24);
  const profileId = randomToken(12);

  const profile: Profile = {
    profile_id: profileId,
    statements: [],
  };

  await env.LV_KV.put(tokenKey(token), profileId);
  await env.LV_KV.put(profileKey(profileId), JSON.stringify(profile));

  return json({ token, profile_id: profileId });
};
