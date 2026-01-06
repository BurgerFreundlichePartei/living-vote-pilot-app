from __future__ import annotations

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from typing import Any, Dict, List, Optional

from . import storage

app = FastAPI(title="Living Vote Pilot", version="0.1.0")


class Statement(BaseModel):
    topic: str
    value: Any


class ProfilePatch(BaseModel):
    token: str
    public: Optional[bool] = None
    statements: Optional[List[Statement]] = None


@app.post("/issue")
def issue() -> Dict[str, str]:
    token, profile_id = storage.issue_token()
    return {"token": token, "profile_id": profile_id}


@app.get("/my-profile")
def my_profile(token: str) -> Dict[str, Any]:
    p = storage.get_profile_by_token(token)
    if not p:
        raise HTTPException(status_code=404, detail="Unknown token")
    return p


@app.post("/update-profile")
def update_profile(patch: ProfilePatch) -> Dict[str, Any]:
    update: Dict[str, Any] = {}
    if patch.public is not None:
        update["public"] = patch.public
    if patch.statements is not None:
        update["statements"] = [s.model_dump() for s in patch.statements]

    p = storage.update_profile(patch.token, update)
    if not p:
        raise HTTPException(status_code=404, detail="Unknown token")
    return p


@app.get("/aggregate")
def aggregate() -> Dict[str, Any]:
    return storage.aggregate()
