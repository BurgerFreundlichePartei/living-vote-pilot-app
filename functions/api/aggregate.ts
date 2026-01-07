import { Env, json, profileKey } from "./_util";

export const onRequestGet: PagesFunction<Env> = async ({ env }) => {
  // List all profiles (pilot-scale)
  const listed = await env.LV_KV.list({ prefix: "profile:" });

  let profilesTotal = 0;
  const topicCounts: Record<string, number> = {};

  for (const k of listed.keys) {
    const raw = await env.LV_KV.get(k.name);
    if (!raw) continue;
    profilesTotal++;

    const p = JSON.parse(raw);
    const statements = Array.isArray(p?.statements) ? p.statements : [];
    for (const s of statements) {
      const topic = String(s?.topic ?? "unknown");
      topicCounts[topic] = (topicCounts[topic] ?? 0) + 1;
    }
  }

  return json({
    profiles_total: profilesTotal,
    topic_counts: topicCounts,
  });
};
