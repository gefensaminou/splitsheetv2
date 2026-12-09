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

-- ============ The Wall (public archive) ============
-- Applied to the live project as migrations splitsheet_wall and lock_down_rate_limit_fn.
-- Cards only land here when someone ticks "Post to the wall" on export. The GC card
-- can never be posted, so no money figure ever reaches these tables.

create table if not exists public.profiles (
  handle text primary key check (handle ~ '^[a-z0-9._]{2,30}$'),
  user_id uuid not null unique references auth.users on delete cascade,
  display_name text check (char_length(display_name) <= 60),
  city text check (char_length(city) <= 60),
  status text check (status in ('bookings','shooters','sets')),
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create policy "profiles are public" on public.profiles for select to anon, authenticated using (true);
create policy "claim own handle"    on public.profiles for insert to authenticated with check (auth.uid() = user_id);
create policy "edit own handle"     on public.profiles for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "release own handle"  on public.profiles for delete to authenticated using (auth.uid() = user_id);

create table if not exists public.cards (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id uuid references auth.users on delete set null,
  handle text check (handle ~ '^[a-z0-9._]{2,30}$'),
  kind text not null default 'recap' check (kind in ('recap','countdown')),
  title text not null check (char_length(title) between 1 and 120),
  venue text check (char_length(venue) <= 80),
  city text check (char_length(city) <= 60),
  city_slug text generated always as (
    nullif(btrim(regexp_replace(lower(coalesce(city,'')), '[^a-z0-9]+', '-', 'g'), '-'), '')
  ) stored,
  event_date date,
  stats jsonb not null default '[]'::jsonb,
  credits jsonb not null default '[]'::jsonb,
  badge text check (char_length(badge) <= 40),
  image_path text not null check (char_length(image_path) <= 300),
  w int, h int,
  tier text not null default 'community' check (tier in ('verified','community')),
  hidden boolean not null default false
);
create index if not exists cards_recent on public.cards (created_at desc) where not hidden;
create index if not exists cards_city   on public.cards (city_slug, created_at desc) where not hidden;
create index if not exists cards_handle on public.cards (handle, created_at desc) where not hidden;
alter table public.cards enable row level security;
create policy "wall is public" on public.cards for select to anon, authenticated using (not hidden);
create policy "post to the wall" on public.cards for insert to anon, authenticated with check (
  (user_id is null or user_id = auth.uid())
  and (auth.uid() is not null or handle is not null)
  and (tier = 'community' or auth.uid() is not null)
);
create policy "edit own cards"   on public.cards for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "delete own cards" on public.cards for delete to authenticated using (user_id = auth.uid());

create or replace function public.cards_rate_limit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  select count(*) into n from public.cards
   where created_at > now() - interval '1 day'
     and ( (new.user_id is not null and user_id = new.user_id)
        or (new.user_id is null and handle = new.handle) );
  if n >= 25 then
    raise exception 'That handle has posted its 25 cards for today.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
revoke all on function public.cards_rate_limit() from public, anon, authenticated;
drop trigger if exists cards_rate on public.cards;
create trigger cards_rate before insert on public.cards for each row execute function public.cards_rate_limit();

create table if not exists public.card_tags (
  card_id uuid not null references public.cards on delete cascade,
  handle text not null check (handle ~ '^[a-z0-9._]{2,30}$'),
  role text check (role in ('promoter','photographer','dj','crew')),
  approved boolean,                      -- null = waiting in the claimed owner's inbox
  primary key (card_id, handle)
);
create index if not exists tags_handle on public.card_tags (handle, approved);
alter table public.card_tags enable row level security;
create policy "tags are public"  on public.card_tags for select to anon, authenticated using (true);
create policy "tag on a card"    on public.card_tags for insert to anon, authenticated with check (approved is null);
create policy "approve own tags" on public.card_tags for update to authenticated
  using (handle in (select p.handle from public.profiles p where p.user_id = auth.uid()))
  with check (handle in (select p.handle from public.profiles p where p.user_id = auth.uid()));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('cards','cards', true, 300000, array['image/webp','image/jpeg'])
on conflict (id) do update set public = true, file_size_limit = 300000,
  allowed_mime_types = array['image/webp','image/jpeg'];
drop policy if exists "card images are public" on storage.objects;
create policy "card images are public" on storage.objects for select to anon, authenticated using (bucket_id = 'cards');
drop policy if exists "upload a card image" on storage.objects;
create policy "upload a card image" on storage.objects for insert to anon, authenticated with check (bucket_id = 'cards');

-- Hiding a card you need gone (run as yourself in the SQL editor):
--   update public.cards set hidden = true where id = '...';
