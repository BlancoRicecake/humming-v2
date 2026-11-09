"""Centralised env-var loader (Pydantic Settings).

Loaded once at import time. Missing optional vars default to None so the
backend can boot without IAP / R2 / Supabase configured (e.g. local
``/analyze`` development).
"""
from __future__ import annotations

import os
from functools import lru_cache
from typing import Optional

from pydantic import AliasChoices, Field

try:
    from pydantic_settings import BaseSettings, SettingsConfigDict
except ImportError:  # pragma: no cover — pydantic-settings is in requirements
    from pydantic import BaseSettings  # type: ignore
    SettingsConfigDict = None  # type: ignore


class Settings(BaseSettings):
    # Supabase
    supabase_url: Optional[str] = None
    supabase_service_role_key: Optional[str] = None
    supabase_anon_key: Optional[str] = None
    supabase_jwt_secret: Optional[str] = None  # used to verify user JWT locally

    # Cloudflare R2 (S3-compatible)
    r2_access_key_id: Optional[str] = None
    r2_secret_access_key: Optional[str] = None
    r2_endpoint: Optional[str] = None
    r2_bucket: Optional[str] = None
    r2_public_base_url: Optional[str] = None  # https://cdn.example.com
    # /storage + /projects (cloud backup) answer 404 until the feature ships.
    cloud_sync_enabled: bool = False
    # Emergency read-only mode: stop issuing uploads/commits while list,
    # restore/download and user-requested deletion remain available.
    cloud_backup_writes_enabled: bool = True
    # Enable only after migration 006 and a dry-run of the bounded worker.
    cloud_cleanup_enabled: bool = False

    # Apple App Store Server API
    # NOTE: App Store Server API JWTs use the App Store Connect issuer UUID
    # (Users and Access → Integrations) as `iss`. The Team ID is rejected with
    # 401, which silently broke every server-side lookup until 2026-10-04.
    apple_shared_secret: Optional[str] = None  # Legacy verifyReceipt fallback
    apple_bundle_id: Optional[str] = None
    apple_team_id: Optional[str] = None
    apple_iap_key_id: Optional[str] = None
    apple_iap_private_key: Optional[str] = None  # Inline PEM (.p8 contents)
    apple_iap_private_key_path: Optional[str] = None  # Path to .p8 file
    # Back-compat shims (older deploys used these names)
    apple_key_id: Optional[str] = None
    apple_issuer_id: Optional[str] = None
    apple_private_key: Optional[str] = None
    apple_environment: str = "production"  # "sandbox" | "production"
    # Sandbox-environment transactions (TestFlight / sandbox testers) are
    # accepted by default so internal testers can exercise Pro. Set
    # APPLE_ACCEPT_SANDBOX=0 in production to refuse them. Either way the
    # environment is recorded on the subscription row.
    apple_accept_sandbox: bool = True
    apple_iap_product_monthly: Optional[str] = None
    apple_iap_product_yearly: Optional[str] = None
    # Optional PEM override for the pinned Apple root (rotation / tests).
    apple_root_ca_pem: Optional[str] = None

    # Google Play Developer API
    # 두 env 이름을 모두 허용한다 — 코드 표준은 GOOGLE_SERVICE_ACCOUNT_JSON 이지만
    # SETUP.md / .env.secrets.example / fly.toml 은 GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
    # 을 쓴다. 과거 이 이름 불일치로 서비스계정이 None → Play 영수증 검증이 503 으로
    # 실패한 적이 있어(alias 부재), 양쪽 다 읽도록 고정. canonical(첫 번째)이 우선.
    google_service_account_json: Optional[str] = Field(
        default=None,
        validation_alias=AliasChoices(
            "google_service_account_json",       # GOOGLE_SERVICE_ACCOUNT_JSON
            "google_play_service_account_json",  # GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
        ),
    )  # raw JSON string
    google_package_name: Optional[str] = None
    # Google Pub/Sub push (RTDN) webhook auth — see /iap/webhook/google.
    # Configure at least ONE in production, else the endpoint fails closed:
    #   GOOGLE_PUBSUB_AUDIENCE — expected OIDC `aud` (usually the push URL);
    #                            verifies the SA-signed token Pub/Sub attaches.
    #   GOOGLE_PUBSUB_SA_EMAIL — (optional) pin the authorized service account.
    #   IAP_WEBHOOK_SECRET     — shared secret via ?token= / X-Webhook-Token.
    google_pubsub_audience: Optional[str] = None
    google_pubsub_sa_email: Optional[str] = None
    iap_webhook_secret: Optional[str] = None

    # Observability
    sentry_dsn: Optional[str] = None
    sentry_traces_sample_rate: float = 0.1
    # fly.toml sets ENV=production while older code read ENVIRONMENT — accept
    # both so production is never mistaken for dev (Sentry env tag, webhook
    # auth gating). Canonical name first.
    environment: str = Field(
        default="dev",
        validation_alias=AliasChoices("environment", "env"),
    )

    # Misc
    # Comma-separated CORS origins (CORS_ALLOW_ORIGINS). "*" keeps today's
    # behaviour; set e.g. "https://humtrack.app" to tighten.
    cors_allow_origins: str = "*"
    max_body_bytes: int = 2 * 1024 * 1024  # 2MB
    presign_max_bytes: int = 5 * 1024 * 1024  # 5MB
    presign_ttl_sec: int = 300
    # Store-review Pro access (app/review_access.py): one Auth UUID until a
    # timezone-qualified instant at most 14 days ahead. Off unless both are set;
    # never touches subscriptions or receipts. Set as server secrets, not in code.
    review_pro_user_id: Optional[str] = None
    review_pro_expires_at: Optional[str] = None
    # /iap/verify makes an outbound Apple/Google call per request — cap per user.
    iap_verify_per_minute: int = 10
    # /health/iap-notifications: alert when a store has owed a notification
    # for longer than this without one arriving.
    iap_notification_max_age_days: int = 5

    # Priority analysis (app/priority.py). DSP = /analyze, /process_vocal,
    # /process_fx, /autotune, /assist; render = FluidSynth endpoints. Slot
    # counts are bounded by RAM on the 1 GB VM (see the gates in main.py).
    priority_dsp_slots: int = 2
    priority_dsp_pro_reserved: int = 1
    priority_render_slots: int = 1
    priority_render_pro_reserved: int = 0
    priority_free_max_wait_sec: float = 5.0
    # Optional shared token for /health/iap-notifications (X-Health-Token or
    # Bearer). Unset = open, as before.
    iap_health_token: Optional[str] = None

    # Optional symbolic arrangement provider. Disabled by default so no
    # unlicensed model weights or provider credentials can enter production by
    # accident. The provider speaks the versioned HumTrack SongSpec contract.
    arrangement_enabled: bool = False
    arrangement_provider: str = "disabled"
    arrangement_base_url: Optional[str] = None
    arrangement_api_key: Optional[str] = None
    arrangement_timeout_sec: float = 45.0

    @property
    def is_production(self) -> bool:
        return (self.environment or "dev").strip().lower() in ("production", "prod")

    # --- Apple resolution helpers ------------------------------------------
    def resolve_apple_key_id(self) -> Optional[str]:
        return self.apple_iap_key_id or self.apple_key_id

    def resolve_apple_issuer(self) -> Optional[str]:
        # App Store Server API `iss` is the issuer UUID, never the Team ID.
        return self.apple_issuer_id

    def resolve_apple_private_key(self) -> Optional[str]:
        """Return PEM contents. Prefer inline env, then path on disk."""
        if self.apple_iap_private_key:
            return self.apple_iap_private_key
        if self.apple_private_key:
            return self.apple_private_key
        path = self.apple_iap_private_key_path
        if path:
            try:
                # Allow relative to backend/ working dir
                with open(path, "r", encoding="utf-8") as f:
                    return f.read()
            except FileNotFoundError:
                return None
        return None

    def accepted_apple_product_ids(self) -> set[str]:
        return {p for p in (self.apple_iap_product_monthly,
                            self.apple_iap_product_yearly) if p}

    if SettingsConfigDict is not None:
        model_config = SettingsConfigDict(env_file=".env", case_sensitive=False, extra="ignore")
    else:  # pydantic v1 fallback
        class Config:  # type: ignore
            env_file = ".env"
            case_sensitive = False


@lru_cache
def get_settings() -> Settings:
    return Settings()
