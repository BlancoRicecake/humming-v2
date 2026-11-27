-- One free export per account (biz-001 C). PREPARED ONLY: not applied anywhere.
-- Apply after 001_initial_schema.sql. No rows are inserted; nothing existing
-- changes. Until it is applied GET / POST /account/free-export answer 503 and
-- the program shows the subscription window as before.
begin;

create table if not exists public.free_exports (
  -- the account that used its free export; the row goes with the account
  user_id uuid primary key references auth.users(id) on delete cascade,
  used_at timestamptz not null default now(),
  -- for the record only
  export_type text check (export_type is null or export_type in ('wav', 'mp3', 'midi', 'stems')),
  platform text check (platform is null or platform in ('windows', 'macos', 'linux', 'android', 'ios'))
);

-- Only the backend (service role) reads and writes it: a client could
-- otherwise delete its own row and export for free again.
alter table public.free_exports enable row level security;
revoke all on table public.free_exports from anon, authenticated;

commit;
