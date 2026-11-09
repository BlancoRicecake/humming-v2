"""Store-review Pro access for one Auth user, for a short server-set window.

Off by default. Active only when BOTH settings are present and valid:

  REVIEW_PRO_USER_ID     the reviewer account's Supabase Auth UUID (canonical form)
  REVIEW_PRO_EXPIRES_AT  ISO-8601 instant WITH a timezone, in the future and at
                         most MAX_WINDOW from now

Anything else (one missing, malformed UUID, naive or unparseable time, past,
too far ahead, a different caller) grants nothing. This module never reads or
writes subscriptions, receipts or store state; callers consult it only after a
real store entitlement was found NOT to grant Pro, so a paying user's record
and response always win. The grant ends by itself at the expiry, even if the
setting is left behind. The configured UUID is never logged.
"""
from __future__ import annotations

import logging
import uuid
from datetime import datetime, timedelta, timezone
from typing import Optional

from .settings import get_settings

logger = logging.getLogger("humming.review_access")

# Long enough for a store review round, short enough that a forgotten setting
# cannot become a standing free entitlement.
MAX_WINDOW = timedelta(days=14)

# Reported as ``access`` on GET /iap/status while the grant is in effect.
REVIEW_ACCESS = "review"


def _canonical_uuid(raw: object) -> Optional[uuid.UUID]:
    if not isinstance(raw, str):
        return None
    text = raw.strip().lower()
    try:
        value = uuid.UUID(text)
    except ValueError:
        return None
    # uuid.UUID also accepts braces, urn: and unhyphenated hex; only the
    # canonical 8-4-4-4-12 form is a deliberate configuration.
    return value if str(value) == text else None


def _aware_time(raw: object) -> Optional[datetime]:
    if not isinstance(raw, str) or not raw.strip():
        return None
    try:
        value = datetime.fromisoformat(raw.strip().replace("Z", "+00:00"))
    except ValueError:
        return None
    if value.tzinfo is None or value.utcoffset() is None:
        return None  # an instant without a timezone is ambiguous: refuse
    return value.astimezone(timezone.utc)


def review_access_until(user_id: Optional[str], now: Optional[datetime] = None) -> Optional[datetime]:
    """Expiry of the review grant if it applies to ``user_id`` at ``now``, else None."""
    settings = get_settings()
    raw_user = settings.review_pro_user_id
    raw_until = settings.review_pro_expires_at
    if not raw_user and not raw_until:
        return None  # the normal, switched-off state
    grantee = _canonical_uuid(raw_user)
    until = _aware_time(raw_until)
    if grantee is None or until is None:
        logger.warning("review Pro access ignored: settings incomplete or invalid")
        return None
    now = now or datetime.now(timezone.utc)
    if until <= now:
        return None
    if until - now > MAX_WINDOW:
        logger.warning("review Pro access ignored: expiry is more than %s ahead", MAX_WINDOW)
        return None
    caller = _canonical_uuid(user_id)
    if caller is None or caller != grantee:
        return None
    logger.info("review Pro access applied until %s", until.isoformat())
    return until
