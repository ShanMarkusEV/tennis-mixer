-- Admin "Minggu ini": the Sunday traction check (section 1f of the product notes).
--   1. this week (last 7 days) against the 7 days before: funnel, new players, returns, shares
--   2. the five Fase 1 gates week by week (cumulative, as of the end of each week), to see the trend
--   3. "count only other players": accounts and devices on admin_exclude are left out of every number here
--   4. players to nudge: one finished diary session a week or more ago and no second one,
--      or a session started but never finished
-- Nothing here changes existing data. Usage events stay anonymous: devices are excluded only by their random code,
-- and the only device guesses offered (candidates) are matched against the admins' own diary sessions.

create table public.admin_exclude (
  kind text not null check (kind in ('user', 'device')),
  id text not null check (char_length(id) between 1 and 64),
  label text check (char_length(label) <= 80),
  added_at timestamptz not null default now(),
  primary key (kind, id)
);
alter table public.admin_exclude enable row level security;   -- no policies: only through the admin functions below
revoke all on public.admin_exclude from anon, authenticated;
-- Start with the admins themselves (the creator's own play would otherwise count toward the gates).
insert into public.admin_exclude (kind, id, label) select 'user', a.user_id::text, 'Admin' from public.admins a
  on conflict do nothing;

-- Add (add = true) or remove one account or device from the "other players only" numbers.
create function public.admin_exclude_set(kind text, id text, label text default null, add boolean default true)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.require_admin();
  if kind not in ('user', 'device') then raise exception 'Bad kind'; end if;
  if kind = 'device' and id !~ '^[0-9a-f]{16}$' then raise exception 'Bad device code'; end if;
  if kind = 'user' and id !~ '^[0-9a-f-]{36}$' then raise exception 'Bad user id'; end if;
  if add then
    insert into public.admin_exclude (kind, id, label) values (admin_exclude_set.kind, admin_exclude_set.id, nullif(trim(admin_exclude_set.label), ''))
      on conflict on constraint admin_exclude_pkey do update set label = coalesce(excluded.label, public.admin_exclude.label);
  else
    delete from public.admin_exclude x where x.kind = admin_exclude_set.kind and x.id = admin_exclude_set.id;
  end if;
  perform public.admin_note(case when add then 'exclude' else 'include' end, kind || ':' || id, jsonb_build_object('label', label));
end;
$$;
revoke execute on function public.admin_exclude_set(text, text, text, boolean) from public, anon;
grant execute on function public.admin_exclude_set(text, text, text, boolean) to authenticated;

create function public.admin_weekly(others_only boolean default true)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  wk date := date_trunc('week', now() at time zone 'Asia/Jakarta')::date;   -- Monday of this week, Jakarta
begin
  perform public.require_admin();
  return (
    with xu as (select id::uuid as user_id from public.admin_exclude where kind = 'user' and others_only),
    xd as (select id as device from public.admin_exclude where kind = 'device' and others_only),
    fin as (select p.*, row_number() over (partition by p.user_id order by p.ended_at) as nth
            from public.plays p where p.ended_at is not null and p.user_id not in (select user_id from xu)),
    fin2 as (select *, (jsonb_array_length(games) >= 3) as g3,
      (cardinality(coalesce(good, '{}')) + cardinality(coalesce(bad, '{}')) > 0
        or exists (select 1 from jsonb_array_elements(games) x(j)
                   where jsonb_array_length(coalesce(x.j -> 'good', '[]')) + jsonb_array_length(coalesce(x.j -> 'bad', '[]')) > 0)) as tagged
      from fin),
    ev as (select e.device, e.event, e.created_at from public.events e
           where e.event in ('open', 'onboard', 'play_start', 'play_game', 'play_end', 'play_share')
             and e.device not in (select device from xd)),
    -- Two 7-day windows: this week (last 7 days) and the one before.
    win as (select 0 as k, now() - interval '7 days' as a, now() as b
            union all select 1, now() - interval '14 days', now() - interval '7 days'),
    -- Twelve calendar weeks (Monday to Sunday, Jakarta), oldest first; e = the moment the week ends (or now).
    weeks as (select w::date as w, (w::date::timestamp at time zone 'Asia/Jakarta') as s,
                     least(((w::date + 7)::timestamp at time zone 'Asia/Jakarta'), now()) as e
              from generate_series(wk - 77, wk, interval '7 days') w)
    select jsonb_build_object(
      'others_only', others_only,
      'review', (select jsonb_agg(jsonb_build_object('k', win.k,
          'finished', (select count(*) from fin2 where ended_at > win.a and ended_at <= win.b),
          'players', (select count(distinct user_id) from fin2 where ended_at > win.a and ended_at <= win.b),
          'new', (select count(*) from fin2 where nth = 1 and ended_at > win.a and ended_at <= win.b),
          'returned', (select count(*) from fin2 where nth = 2 and ended_at > win.a and ended_at <= win.b),
          'g3', (select count(*) from fin2 where g3 and ended_at > win.a and ended_at <= win.b),
          'tagged', (select count(*) from fin2 where tagged and ended_at > win.a and ended_at <= win.b),
          'shares', (select count(*) from ev where event = 'play_share' and created_at > win.a and created_at <= win.b),
          'funnel', (select jsonb_object_agg(s.event, (select count(distinct device) from ev
                       where ev.event = s.event and ev.created_at > win.a and ev.created_at <= win.b))
                     from unnest(array['open', 'onboard', 'play_start', 'play_game', 'play_end', 'play_share']) s(event))
        ) order by win.k) from win),
      -- The gates as they stood at the end of each week, same definitions as admin_play_stats.
      'weeks', (select jsonb_agg(jsonb_build_object('w', weeks.w,
          'finished', (select count(*) from fin2 where ended_at < weeks.e),
          'finished_wk', (select count(*) from fin2 where ended_at < weeks.e and ended_at >= weeks.s),
          'players', (select count(distinct user_id) from fin2 where ended_at < weeks.e),
          'returning', (select count(*) from fin2 where nth = 2 and ended_at < weeks.e),
          'g3', (select count(*) from fin2 where g3 and ended_at < weeks.e),
          'tagged', (select count(*) from fin2 where tagged and ended_at < weeks.e),
          'shares', (select count(*) from ev where event = 'play_share' and created_at < weeks.e)) order by weeks.w) from weeks),
      -- The gates now, with the same filter.
      'now', jsonb_build_object(
        'finished', (select count(*) from fin2),
        'players', (select count(distinct user_id) from fin2),
        'players_7d', (select count(distinct user_id) from fin2 where ended_at > now() - interval '7 days'),
        'returning', (select count(*) from fin2 where nth = 2),
        'g3', (select count(*) from fin2 where g3),
        'tagged', (select count(*) from fin2 where tagged),
        'shares', (select count(*) from ev where event = 'play_share')),
      -- Who to message: one finished session at least 7 days ago and nothing since, newest first.
      'nudge', (select coalesce(jsonb_agg(to_jsonb(z) order by z.ended_at desc), '[]') from (
        select f.user_id, coalesce(pl.name, pr.display_name, u.raw_user_meta_data ->> 'full_name') as name, u.email,
          coalesce(u.is_anonymous, false) as guest, f.ended_at, f.place, f.format, jsonb_array_length(f.games) as games,
          (select count(*) from jsonb_array_elements(f.games) x(j) where x.j ->> 'res' = 'W') as wins,
          (select count(*) from jsonb_array_elements(f.games) x(j) where x.j ->> 'res' = 'L') as losses,
          (select count(*) from public.coach_sessions c where c.user_id = f.user_id) as coach,
          (select count(*) from public.plays o where o.user_id = f.user_id and o.ended_at is null) as open_plays
        from fin2 f join auth.users u on u.id = f.user_id
        left join public.profiles pr on pr.id = u.id
        left join lateral (select p.name from public.players p where p.user_id = u.id and p.merged_into is null limit 1) pl on true
        where f.nth = 1 and f.ended_at < now() - interval '7 days'
          and not exists (select 1 from fin2 g where g.user_id = f.user_id and g.nth = 2)
        order by f.ended_at desc limit 100) z),
      -- Started a diary session more than a day ago and never finished any.
      'stuck', (select coalesce(jsonb_agg(to_jsonb(z) order by z.started_at desc), '[]') from (
        select p.user_id, coalesce(pl.name, pr.display_name, u.raw_user_meta_data ->> 'full_name') as name, u.email,
          coalesce(u.is_anonymous, false) as guest, max(p.started_at) as started_at, count(*) as open_plays,
          max(jsonb_array_length(p.games)) as games
        from public.plays p join auth.users u on u.id = p.user_id
        left join public.profiles pr on pr.id = u.id
        left join lateral (select x.name from public.players x where x.user_id = u.id and x.merged_into is null limit 1) pl on true
        where p.ended_at is null and p.started_at < now() - interval '1 day'
          and p.user_id not in (select user_id from xu)
          and not exists (select 1 from public.plays d where d.user_id = p.user_id and d.ended_at is not null)
        group by p.user_id, pl.name, pr.display_name, u.raw_user_meta_data, u.email, u.is_anonymous
        order by max(p.started_at) desc limit 100) z),
      -- What is left out, with names for accounts.
      'excluded', (select coalesce(jsonb_agg(jsonb_build_object('kind', x.kind, 'id', x.id, 'label', x.label,
          'name', coalesce(pr.display_name, u.raw_user_meta_data ->> 'full_name'), 'email', u.email,
          'admin', exists (select 1 from public.admins a where a.user_id::text = x.id)) order by x.kind desc, x.added_at), '[]')
        from public.admin_exclude x
        left join auth.users u on x.kind = 'user' and u.id::text = x.id
        left join public.profiles pr on pr.id = u.id),
      -- Devices that are probably an admin's own: they sent "play_end" within 3 minutes of an admin finishing a diary session.
      'candidates', (select coalesce(jsonb_agg(jsonb_build_object('device', z.device, 'hits', z.hits, 'last', z.last) order by z.hits desc), '[]') from (
        select e.device, count(distinct p.id) as hits, max(e.created_at) as last
        from public.plays p join public.admins a on a.user_id = p.user_id
        join public.events e on e.event = 'play_end' and e.created_at between p.ended_at - interval '3 minutes' and p.ended_at + interval '3 minutes'
        where p.ended_at is not null
          and not exists (select 1 from public.admin_exclude x where x.kind = 'device' and x.id = e.device)
        group by e.device) z)));
end;
$$;
revoke execute on function public.admin_weekly(boolean) from public, anon;
grant execute on function public.admin_weekly(boolean) to authenticated;
