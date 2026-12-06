-- SplitSheet database. Run this once in Supabase: SQL Editor > New query > paste > Run.

-- ============ Events people save (My events, Your run) ============
create table if not exists public.nights (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  series text,
  date date,
  data jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists nights_user_date on public.nights (user_id, date desc);
alter table public.nights enable row level security;
create policy "read own nights"   on public.nights for select using (auth.uid() = user_id);
create policy "add own nights"    on public.nights for insert with check (auth.uid() = user_id);
create policy "edit own nights"   on public.nights for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "delete own nights" on public.nights for delete using (auth.uid() = user_id);

-- Per-user settings, such as numbers typed over on a run recap card
create table if not exists public.user_state (
  user_id uuid primary key default auth.uid() references auth.users on delete cascade,
  run_overrides jsonb not null default '{}',
  updated_at timestamptz not null default now()
);
alter table public.user_state enable row level security;
create policy "read own state"  on public.user_state for select using (auth.uid() = user_id);
create policy "add own state"   on public.user_state for insert with check (auth.uid() = user_id);
create policy "edit own state"  on public.user_state for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

create or replace function public.touch_updated_at() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;
drop trigger if exists nights_touch on public.nights;
create trigger nights_touch before update on public.nights for each row execute function public.touch_updated_at();
drop trigger if exists state_touch on public.user_state;
create trigger state_touch before update on public.user_state for each row execute function public.touch_updated_at();

-- Lets a signed-in user delete their own account and everything in it
create or replace function public.delete_my_account() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid();
$$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- ============ Anonymous funnel events (write-only from the site) ============
create table if not exists public.analytics_events (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  event text not null check (char_length(event) <= 40),
  visit text check (char_length(visit) <= 20),
  view text,
  ref text,
  mobile boolean,
  in_app boolean,
  props jsonb not null default '{}'
);
create index if not exists analytics_at on public.analytics_events (at desc);
alter table public.analytics_events enable row level security;
create policy "anyone can log an event" on public.analytics_events for insert to anon, authenticated with check (true);
-- no select policy: only you can read these, from the dashboard

-- ============ Bug reports and look requests ============
create table if not exists public.feedback (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  kind text,
  message text not null check (char_length(message) <= 4000),
  contact text,
  csv_columns jsonb,
  page text,
  ua text
);
alter table public.feedback enable row level security;
create policy "anyone can send feedback" on public.feedback for insert to anon, authenticated with check (true);

-- ============ Views to read in the SQL editor ============
-- Visits per day, and how far each visit got
create or replace view public.funnel_daily with (security_invoker = true) as
select date_trunc('day', at)::date as day,
  count(distinct visit) filter (where event = 'view_main')       as landed,
  count(distinct visit) filter (where event = 'view_app')        as opened_builder,
  count(distinct visit) filter (where event = 'csv_import')      as imported_csv,
  count(distinct visit) filter (where event in ('download','download_all','video')) as downloaded,
  count(distinct visit) filter (where event = 'share_open')      as opened_share,
  count(distinct visit) filter (where event = 'signed_in')       as signed_in,
  count(distinct visit) filter (where event = 'save_night')      as saved_a_night,
  count(distinct visit) filter (where in_app)                    as from_instagram_or_whatsapp
from public.analytics_events group by 1 order by 1 desc;

-- Which templates people actually export
create or replace view public.template_leaderboard with (security_invoker = true) as
select props->>'theme' as look, props->>'font' as typeface, props->>'accent' as accent,
  props->>'size' as size, props->>'card' as card, (props->>'photo')::boolean as with_photo,
  count(*) as exports, count(distinct visit) as visits
from public.analytics_events
where event in ('download','download_all','video')
group by 1,2,3,4,5,6 order by exports desc;

-- CSV imports that failed, next to the bug reports about them
create or replace view public.csv_failures with (security_invoker = true) as
select date_trunc('day', at)::date as day, count(*) filter (where (props->>'ok')::boolean is false) as failed,
  count(*) filter (where (props->>'ok')::boolean) as worked
from public.analytics_events where event = 'csv_import' group by 1 order by 1 desc;

revoke all on public.funnel_daily, public.template_leaderboard, public.csv_failures from anon, authenticated;
