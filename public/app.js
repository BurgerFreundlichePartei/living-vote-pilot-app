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
