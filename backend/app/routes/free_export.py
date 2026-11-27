"""One free export per account (biz-001 C, migration ``010_free_export.sql``).

A free account may export once. The program asks before it shows its export
button (``GET``), makes the file itself, and records the use only after the
file was made (``POST``) — a failed or cancelled export costs nothing.

Recording is idempotent: a second ``POST`` answers with the time of the first
one and changes nothing, so the program may send it again after a lost
answer. Two PCs exporting at the very same moment can both get their file;
that is accepted for a one-time gift.

The row lives in ``public.free_exports`` (service role only; no client
policy). Deleting the account deletes the row with it. A subscriber's exports
are never recorded here: the program does not ask while the account is Pro.

Until the migration is applied both routes answer 503 and the program falls
back to what it did before (the subscription window).

Signed out, the program sends ``GET`` without a token to learn whether this
server counts free exports at all: 401 here means "yes, sign in" (a server
without these routes answers 404). Keep the auth dependency on ``GET`` so
that stays true.
"""
from __future__ import annotations

import logging
from datetime import datetime, timezone
from typing import Literal, Optional

import anyio
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from ..deps import CurrentUser, _parse_ts, get_current_user, require_supabase

logger = logging.getLogger(__name__)
router = APIRouter()

TABLE = "free_exports"


class FreeExportState(BaseModel):
    available: bool
    used_at: Optional[datetime] = None


class FreeExportUse(BaseModel):
    # what was made, for the record only (it does not change the answer)
    export_type: Optional[Literal["wav", "mp3", "midi", "stems"]] = None
    platform: Optional[Literal["windows", "macos", "linux", "android", "ios"]] = None


class FreeExportUsed(FreeExportState):
    # True when this account had already used it before this request
    already: bool = False


def _row(sb, user_id: str) -> Optional[dict]:
    rows = sb.table(TABLE).select("user_id,used_at").eq("user_id", user_id).limit(1).execute().data
    return rows[0] if rows else None


def _state(row: Optional[dict]) -> FreeExportState:
    return FreeExportState(available=row is None, used_at=_parse_ts((row or {}).get("used_at")))


def _use(sb, user_id: str, use: FreeExportUse) -> FreeExportUsed:
    row = _row(sb, user_id)
    if row is not None:
        return FreeExportUsed(available=False, used_at=_parse_ts(row.get("used_at")), already=True)
    now = datetime.now(timezone.utc)
    try:
        sb.table(TABLE).insert({
            "user_id": user_id,
            "used_at": now.isoformat(),
            "export_type": use.export_type,
            "platform": use.platform,
        }).execute()
    except Exception:
        # the same account from another PC at the same moment: its row stands
        row = _row(sb, user_id)
        if row is None:
            raise
        return FreeExportUsed(available=False, used_at=_parse_ts(row.get("used_at")), already=True)
    return FreeExportUsed(available=False, used_at=now, already=False)


@router.get("/account/free-export", response_model=FreeExportState)
async def free_export_state(user: CurrentUser = Depends(get_current_user)):
    """Whether this account still has its one free export."""
    sb = require_supabase()
    try:
        return _state(await anyio.to_thread.run_sync(_row, sb, user.id))
    except Exception:
        logger.exception("free export lookup failed")
        raise HTTPException(503, "free export unavailable")


@router.post("/account/free-export", response_model=FreeExportUsed)
async def free_export_use(payload: Optional[FreeExportUse] = None,
                          user: CurrentUser = Depends(get_current_user)):
    """Record that this account used its free export (after the file was made)."""
    sb = require_supabase()
    try:
        return await anyio.to_thread.run_sync(_use, sb, user.id, payload or FreeExportUse())
    except Exception:
        logger.exception("free export record failed")
        raise HTTPException(503, "free export unavailable")
