"""
Minimal JSON storage for the pilot app.

Data shape (draft):
{
  "tokens": { "<token>": "<profile_id>" },
  "profiles": { "<profile_id>": { ...profile... } }
}
"""

from __future__ import annotations
import json
import os
import secrets
from typing import Any, Dict, Tuple

DATA_FILE = os.path.join(os.path.dirname(__file__), "data.json")


def _load() -> Dict[str, Any]:
    if not os.path.exists(DATA_FILE):
        return {"tokens": {}, "profiles": {}}
    with open(DATA_FILE, "r", encoding="utf-8") as f:
        return json.load(f)


def _save(data: Dict[str, Any]) -> None:
    tmp = DATA_FILE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    os.replace(tmp, DATA_FILE)


def issue_token() -> Tuple[str, str]:
    data = _load()
    token = secrets.token_urlsafe(24)
    profile_id = secrets.token_urlsafe(12)
    data["tokens"][token] = profile_id
    data["profiles"][profile_id] = {"profile_id": profile_id, "statements": []}
    _save(data)
    return token, profile_id


def get_profile_by_token(token: str) -> Dict[str, Any] | None:
    data = _load()
    profile_id = data["tokens"].get(token)
    if not profile_id:
        return None
    return data["profiles"].get(profile_id)


def update_profile(token: str, patch: Dict[str, Any]) -> Dict[str, Any] | None:
    data = _load()
    profile_id = data["tokens"].get(token)
    if not profile_id:
        return None
    profile = data["profiles"].get(profile_id)
    if profile is None:
        return None

    # minimal merge
    for k, v in patch.items():
        profile[k] = v

    data["profiles"][profile_id] = profile
    _save(data)
    return profile


def aggregate() -> Dict[str, Any]:
    data = _load()
    profiles = list(data.get("profiles", {}).values())

    # Example aggregation: count statements per topic
    topic_counts: Dict[str, int] = {}
    for p in profiles:
        for s in p.get("statements", []):
            topic = str(s.get("topic", "unknown"))
            topic_counts[topic] = topic_counts.get(topic, 0) + 1

    return {
        "profiles_total": len(profiles),
        "topic_counts": topic_counts,
    }
