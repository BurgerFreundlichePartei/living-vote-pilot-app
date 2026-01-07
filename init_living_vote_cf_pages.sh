#!/usr/bin/env bash
set -euo pipefail

REPO="${1:-living-vote-pilot-app}"
mkdir -p "$REPO"/{public,functions/api,docs}
cd "$REPO"

cat > wrangler.toml <<'EOF'
name = "living-vote-pilot-app"
compatibility_date = "2025-01-01"

# KV binding used by Pages Functions
kv_namespaces = [
  { binding = "LV_KV", id = "REPLACE_WITH_KV_ID", preview_id = "REPLACE_WITH_KV_PREVIEW_ID" }
]
EOF

cat > public/index.html <<'EOF'
<!doctype html>
<html lang="de">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Living Vote Pilot (Cloudflare)</title>
</head>
<body>
  <h1>Living Vote — Pilot</h1>

  <section>
    <button id="btnIssue">Token ausstellen</button>
    <p><b>Token:</b> <span id="token"></span></p>
  </section>

  <hr />

  <section>
    <h2>Profil</h2>
    <label>Token: <input id="tokenInput" size="50" /></label>
    <button id="btnLoad">Laden</button>

    <h3>Statements</h3>
    <label>Topic: <input id="topic" /></label>
    <label>Value: <input id="value" /></label>
    <button id="btnAdd">Hinzufügen</button>

    <pre id="profileOut"></pre>

    <button id="btnSave">Speichern</button>
  </section>

  <hr />

  <section>
    <h2>Aggregation</h2>
    <button id="btnAgg">Neu laden</button>
    <pre id="aggOut"></pre>
  </section>

  <script src="./app.js"></script>
</body>
</html>
EOF

cat > public/app.js <<'EOF'
const API = ""; // same-origin on Cloudflare Pages: /api/*

let currentProfile = null;
function $(id) { return document.getElementById(id); }

async function issue() {
  const r = await fetch(`${API}/api/issue`, { method: "POST" });
  const j = await r.json();
  $("token").textContent = j.token;
  $("tokenInput").value = j.token;
}

async function loadProfile() {
  const token = $("tokenInput").value.trim();
  const r = await fetch(`${API}/api/my-profile?token=${encodeURIComponent(token)}`);
  if (!r.ok) {
    $("profileOut").textContent = `ERROR: ${r.status}`;
    currentProfile = null;
    return;
  }
  currentProfile = await r.json();
  $("profileOut").textContent = JSON.stringify(currentProfile, null, 2);
}

function addStatement() {
  if (!currentProfile) currentProfile = { statements: [] };
  if (!currentProfile.statements) currentProfile.statements = [];

  const topic = $("topic").value.trim();
  const value = $("value").value.trim();

  currentProfile.statements.push({ topic, value });
  $("profileOut").textContent = JSON.stringify(currentProfile, null, 2);
}

async function saveProfile() {
  const token = $("tokenInput").value.trim();
  if (!currentProfile) return;

  const payload = {
    token,
    statements: (currentProfile.statements || []).map(s => ({ topic: s.topic, value: s.value }))
  };

  const r = await fetch(`${API}/api/update-profile`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload)
  });

  const j = await r.json();
  currentProfile = j;
  $("profileOut").textContent = JSON.stringify(currentProfile, null, 2);
}

async function aggregate() {
  const r = await fetch(`${API}/api/aggregate`);
  const j = await r.json();
  $("aggOut").textContent = JSON.stringify(j, null, 2);
}

$("btnIssue").addEventListener("click", issue);
$("btnLoad").addEventListener("click", loadProfile);
$("btnAdd").addEventListener("click", addStatement);
$("btnSave").addEventListener("click", saveProfile);
$("btnAgg").addEventListener("click", aggregate);
EOF

cat > functions/api/_util.ts <<'EOF'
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
EOF

cat > functions/api/issue.ts <<'EOF'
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
EOF

cat > functions/api/my-profile.ts <<'EOF'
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
EOF

cat > functions/api/update-profile.ts <<'EOF'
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
EOF

cat > functions/api/aggregate.ts <<'EOF'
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
EOF

cat > README.md <<'EOF'
# living-vote-pilot-app (Cloudflare Pages + Functions + KV)

Sprint 001: Minimal Pilot App v0.1

- Frontend: `public/` (GitHub-like static site)
- API: `functions/api/*` (Cloudflare Pages Functions)
- Storage: Cloudflare KV (binding `LV_KV`)

Docs:
- `docs/START_APP.md`
- `docs/DEPLOY_CLOUDFLARE.md`
EOF

cat > PROJECT_INDEX.md <<'EOF'
# PROJECT_INDEX — living-vote-pilot-app

## Status
- Phase: Sprint 001 (Cloudflare Pages + Functions + KV)

## Deliverables
- public/index.html
- public/app.js
- functions/api/{issue,my-profile,update-profile,aggregate}.ts
- wrangler.toml
- docs/START_APP.md
- docs/DEPLOY_CLOUDFLARE.md

## Done
- Local dev läuft
- Token ausstellen / Profil speichern / Aggregation funktioniert
- Deployment auf Cloudflare Pages funktioniert

## TODO (max 10)
- [ ] Optional: /reset endpoint (nur für Dev)
- [ ] Minimaler Pilot-Report Template
- [ ] Minimal auth hardening (rate limit / token length)
EOF

cat > docs/START_APP.md <<'EOF'
# Startanleitung — Living Vote Pilot (Cloudflare Pages)

Diese App läuft als:
- Static Frontend (Pages)
- Serverless API (Pages Functions)
- Storage (KV)

---

## Voraussetzungen

- Node.js (LTS empfohlen)
- Wrangler CLI:
  ```bash
  npm i -g wrangler
