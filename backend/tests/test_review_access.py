"""Store-review Pro access (app/review_access.py) against an in-memory Supabase.

Every UUID here is generated per run; no real account or secret is used.
"""
from __future__ import annotations

import copy
import logging
import uuid
from datetime import datetime, timedelta, timezone

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app import cloud_quota, deps
from app.review_access import MAX_WINDOW, review_access_until
from app.routes import iap as iap_mod
from app.settings import get_settings

from tests.iap_fixtures import FakeAppleChain, FakeSupabase, apple_tx, hs256_token

SECRET = "test-jwt-secret-please-ignore"
REVIEWER = str(uuid.uuid4())
OTHER = str(uuid.uuid4())


def _iso(delta: timedelta) -> str:
    return (datetime.now(timezone.utc) + delta).isoformat()


@pytest.fixture(scope="module")
def chain():
    return FakeAppleChain()


@pytest.fixture
def env(monkeypatch, chain):
    monkeypatch.setenv("SUPABASE_JWT_SECRET", SECRET)
    monkeypatch.setenv("APPLE_ROOT_CA_PEM", chain.root_pem)
    monkeypatch.setenv("APPLE_BUNDLE_ID", "com.example.humtrack")
    monkeypatch.setenv("ENV", "production")
    monkeypatch.delenv("REVIEW_PRO_USER_ID", raising=False)
    monkeypatch.delenv("REVIEW_PRO_EXPIRES_AT", raising=False)
    get_settings.cache_clear()
    yield
    get_settings.cache_clear()


@pytest.fixture
def db(monkeypatch, env):
    fake = FakeSupabase()
    monkeypatch.setattr(iap_mod, "require_supabase", lambda: fake)
    monkeypatch.setattr(deps, "require_supabase", lambda: fake)
    iap_mod._verify_hits.clear()
    return fake


@pytest.fixture
def client():
    from app.main import app
    with TestClient(app) as c:
        yield c


@pytest.fixture
def grant(monkeypatch):
    def set_grant(user_id=REVIEWER, expires_at=None):
        for name, value in (("REVIEW_PRO_USER_ID", user_id), ("REVIEW_PRO_EXPIRES_AT", expires_at)):
            if value is None:
                monkeypatch.delenv(name, raising=False)
            else:
                monkeypatch.setenv(name, value)
        get_settings.cache_clear()
    return set_grant


def auth(user):
    return {"Authorization": f"Bearer {hs256_token(SECRET, user)}"}


def status(client, user):
    r = client.get("/iap/status", headers=auth(user))
    assert r.status_code == 200, r.text
    return r.json()


def cloud_allows(user) -> bool:
    """The cloud write gate must give the same verdict as /iap/status."""
    try:
        cloud_quota.require_cloud_pro(user, tag="test")
        return True
    except HTTPException as e:
        assert e.status_code == 403
        return False


# --- off unless fully and validly configured --------------------------------
def test_off_by_default(client, db):
    j = status(client, REVIEWER)
    assert j["pro"] is False and j["access"] is None
    assert not deps.user_is_pro(REVIEWER) and not cloud_allows(REVIEWER)


def test_active_grant_for_the_one_user_only(client, db, grant):
    until = _iso(timedelta(days=3))
    grant(expires_at=until)
    j = status(client, REVIEWER)
    assert j["pro"] is True and j["access"] == "review"
    assert datetime.fromisoformat(j["expires_at"].replace("Z", "+00:00")) == \
        datetime.fromisoformat(until)
    # nothing was bought: no store, product or status is reported
    assert j["store"] is None and j["product_id"] is None and j["status"] is None
    assert deps.user_is_pro(REVIEWER) and cloud_allows(REVIEWER)
    other = status(client, OTHER)
    assert other["pro"] is False and other["access"] is None
    assert not deps.user_is_pro(OTHER) and not cloud_allows(OTHER)
    # the grant never writes a subscription or receipt
    assert db.tables["subscriptions"] == []


@pytest.mark.parametrize("user_id, expires_at", [
    ("{reviewer}", None),                                   # only the UUID
    (None, "+3d"),                                          # only the time
    ("not-a-uuid", "+3d"),
    ("{reviewer_braced}", "+3d"),                           # non-canonical UUID forms
    ("{reviewer_hex}", "+3d"),
    ("{reviewer}", "2030-01-01T00:00:00"),                  # no timezone
    ("{reviewer}", "naive+3d"),                             # no timezone, inside the window
    ("{reviewer}", "tomorrow"),
    ("{reviewer}", "-1m"),                                  # already over
    ("{reviewer}", "+15d"),                                 # beyond MAX_WINDOW
])
def test_invalid_or_expired_configuration_grants_nothing(client, db, grant, user_id, expires_at):
    ids = {"{reviewer}": REVIEWER, "{reviewer_braced}": "{" + REVIEWER + "}",
           "{reviewer_hex}": REVIEWER.replace("-", "")}
    rel = {"+3d": timedelta(days=3), "-1m": timedelta(minutes=-1), "+15d": timedelta(days=15)}
    if expires_at == "naive+3d":
        expires_at = (datetime.now(timezone.utc) + timedelta(days=3)).replace(tzinfo=None).isoformat()
    grant(user_id=ids.get(user_id, user_id), expires_at=_iso(rel[expires_at]) if expires_at in rel else expires_at)
    j = status(client, REVIEWER)
    assert j["pro"] is False and j["access"] is None
    assert not deps.user_is_pro(REVIEWER) and not cloud_allows(REVIEWER)


def test_grant_ends_by_itself_when_time_passes(client, db, grant, monkeypatch):
    until = datetime.now(timezone.utc) + timedelta(hours=1)
    grant(expires_at=until.isoformat())
    assert status(client, REVIEWER)["pro"] is True
    later = until + timedelta(seconds=1)
    monkeypatch.setattr(iap_mod, "_now_utc", lambda: later)
    j = status(client, REVIEWER)
    assert j["pro"] is False and j["access"] is None
    assert review_access_until(REVIEWER, later) is None
    assert review_access_until(REVIEWER, until - timedelta(seconds=1)) == until


def test_timezone_offsets_are_honoured(db, grant):
    seoul = (datetime.now(timezone.utc) + timedelta(days=1)).astimezone(timezone(timedelta(hours=9)))
    grant(expires_at=seoul.isoformat())
    assert review_access_until(REVIEWER) == seoul.astimezone(timezone.utc)
    grant(user_id=REVIEWER.upper(), expires_at=seoul.isoformat().replace("+09:00", "+0900"))
    assert review_access_until(REVIEWER) is not None
    assert MAX_WINDOW == timedelta(days=14)


# --- the store record always wins --------------------------------------------
def test_paying_users_store_response_is_kept_while_grant_is_on(client, db, grant):
    future = _iso(timedelta(days=20))
    db.tables["subscriptions"].append({"user_id": REVIEWER, "store": "play_store",
                                       "product_id": "humtrack_pro_yearly", "status": "active",
                                       "expires_at": future, "environment": None})
    before = status(client, REVIEWER)
    grant(expires_at=_iso(timedelta(days=2)))
    after = status(client, REVIEWER)
    for key in ("pro", "status", "product_id", "store", "expires_at", "access"):
        assert after[key] == before[key], key
    assert after["access"] is None and after["store"] == "play_store"


def test_lapsed_store_record_is_left_untouched(client, db, grant):
    past = _iso(timedelta(days=-10))
    row = {"user_id": REVIEWER, "store": "play_store", "product_id": "humtrack_pro_monthly_v2",
           "status": "expired", "expires_at": past, "purchase_token": "opaque-test-token"}
    db.tables["subscriptions"].append(row)
    snapshot = copy.deepcopy(db.tables)
    grant(expires_at=_iso(timedelta(days=2)))
    j = status(client, REVIEWER)
    assert j["pro"] is True and j["access"] == "review"
    assert cloud_allows(REVIEWER)
    assert db.tables == snapshot  # subscriptions / notifications unchanged


def test_store_verification_results_are_not_changed_by_the_grant(client, db, grant, chain):
    grant(expires_at=_iso(timedelta(days=2)))
    r = client.post("/iap/verify", headers=auth(REVIEWER),
                    json={"store": "app_store", "receipt_data": chain.sign(apple_tx(expires_in_days=-1))})
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "expired" and r.json()["pro"] is False  # the store's verdict
    assert db.sub(REVIEWER)["status"] == "expired"
    # a real purchase for someone else behaves exactly as before
    r = client.post("/iap/verify", headers=auth(OTHER),
                    json={"store": "app_store",
                          "receipt_data": chain.sign(apple_tx(orig="2000000000000001", txid="2000000000000002"))})
    assert r.status_code == 200 and r.json()["pro"] is True
    assert status(client, OTHER)["access"] is None


def test_configured_uuid_is_not_logged(client, db, grant, caplog):
    grant(expires_at=_iso(timedelta(days=2)))
    with caplog.at_level(logging.DEBUG):
        status(client, REVIEWER)
        grant(user_id="not-a-uuid", expires_at=_iso(timedelta(days=2)))
        status(client, REVIEWER)
    assert REVIEWER not in caplog.text and REVIEWER.replace("-", "") not in caplog.text
