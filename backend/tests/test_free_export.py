"""GET / POST /account/free-export against an in-memory Supabase (biz-001 C).

One free export per account: asked before, recorded after the file was made,
recorded once however often it is sent, never shared between accounts, and
503 (not a wrong "available") while the table is missing.
"""
from __future__ import annotations

import uuid
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.routes import free_export as mod
from app.settings import get_settings

from tests.iap_fixtures import FakeSupabase, hs256_token

SECRET = "test-jwt-secret-please-ignore"
USER_A = str(uuid.uuid4())
USER_B = str(uuid.uuid4())
PATH = "/account/free-export"


@pytest.fixture
def db(monkeypatch):
    monkeypatch.setenv("SUPABASE_JWT_SECRET", SECRET)
    get_settings.cache_clear()
    fake = FakeSupabase()
    fake.pks = {**fake.pks, mod.TABLE: "user_id"}
    monkeypatch.setattr(mod, "require_supabase", lambda: fake)
    yield fake
    get_settings.cache_clear()


@pytest.fixture
def client():
    from app.main import app
    with TestClient(app) as c:
        yield c


def auth(user=USER_A):
    return {"Authorization": f"Bearer {hs256_token(SECRET, user)}"}


def test_a_new_account_has_its_free_export(client, db):
    r = client.get(PATH, headers=auth())
    assert r.status_code == 200
    assert r.json() == {"available": True, "used_at": None}
    assert db.tables.get(mod.TABLE, []) == []  # asking records nothing


def test_recording_uses_it_up(client, db):
    r = client.post(PATH, json={"export_type": "mp3", "platform": "windows"}, headers=auth())
    assert r.status_code == 200
    body = r.json()
    assert body["available"] is False and body["already"] is False and body["used_at"]
    row = db.tables[mod.TABLE][0]
    assert row["user_id"] == USER_A and row["export_type"] == "mp3" and row["platform"] == "windows"
    after = client.get(PATH, headers=auth()).json()
    assert after["available"] is False and after["used_at"] is not None


def test_recording_twice_keeps_the_first(client, db):
    first = client.post(PATH, json={"export_type": "wav"}, headers=auth()).json()
    again = client.post(PATH, json={"export_type": "stems"}, headers=auth())
    assert again.status_code == 200
    assert again.json()["already"] is True and again.json()["available"] is False
    assert again.json()["used_at"] == first["used_at"]
    assert len(db.tables[mod.TABLE]) == 1 and db.tables[mod.TABLE][0]["export_type"] == "wav"


def test_a_body_is_not_needed(client, db):
    r = client.post(PATH, headers=auth())
    assert r.status_code == 200 and r.json()["available"] is False
    assert db.tables[mod.TABLE][0]["export_type"] is None


def test_an_unknown_kind_is_refused_and_records_nothing(client, db):
    r = client.post(PATH, json={"export_type": "flac"}, headers=auth())
    assert r.status_code == 422
    assert db.tables.get(mod.TABLE, []) == []


def test_one_account_does_not_use_up_another(client, db):
    client.post(PATH, json={"export_type": "midi"}, headers=auth(USER_A))
    assert client.get(PATH, headers=auth(USER_B)).json()["available"] is True
    assert client.get(PATH, headers=auth(USER_A)).json()["available"] is False


@pytest.mark.parametrize("method", ["get", "post"])
def test_signed_out_is_refused(client, db, method):
    r = getattr(client, method)(PATH)
    assert r.status_code == 401
    r = getattr(client, method)(PATH, headers={"Authorization": "Bearer not-a-token"})
    assert r.status_code == 401
    assert db.tables.get(mod.TABLE, []) == []


@pytest.mark.parametrize("method", ["get", "post"])
def test_a_missing_table_is_503_never_available(client, db, method, monkeypatch):
    class Broken:
        def table(self, _name):
            raise RuntimeError('relation "public.free_exports" does not exist (42P01)')

    monkeypatch.setattr(mod, "require_supabase", lambda: Broken())
    r = getattr(client, method)(PATH, headers=auth())
    assert r.status_code == 503
    assert "available" not in r.json()


def test_two_pcs_at_the_same_moment_leave_one_row(db):
    """The second insert loses to the first one's row and reports "already"."""
    real = db.table

    class Racing:
        """The other PC's row appears between this request's look and insert."""

        def __init__(self):
            self.looked = False

        def table(self, name):
            query = real(name)
            if not self.looked:
                self.looked = True  # the first look sees no row
                return query
            if not db.tables.get(mod.TABLE):
                db.tables.setdefault(mod.TABLE, []).append(
                    {"user_id": USER_A, "used_at": "2026-11-28T10:00:00+00:00", "export_type": "wav"})
            return query

    used = mod._use(Racing(), USER_A, mod.FreeExportUse(export_type="mp3"))
    assert used.already is True and used.available is False
    assert used.used_at.isoformat() == "2026-11-28T10:00:00+00:00"
    assert len(db.tables[mod.TABLE]) == 1 and db.tables[mod.TABLE][0]["export_type"] == "wav"


def test_the_migration_keeps_the_table_from_clients():
    sql = (Path(__file__).resolve().parents[1] / "migrations" / "010_free_export.sql").read_text(encoding="utf-8")
    assert "user_id uuid primary key references auth.users(id) on delete cascade" in sql
    assert "alter table public.free_exports enable row level security;" in sql
    assert "revoke all on table public.free_exports from anon, authenticated;" in sql
    assert "create policy" not in sql.lower()  # no client can read or delete its row
