-- Dashboard v3 (/ad4min): the overview is now four parts: users, rackets and strings, the personal journal with
-- coaching, and mabar (games generated). This adds one read-only function with the numbers the older functions
-- (admin_stats, admin_play_stats, admin_traction) don't have. Admin only.
-- Safe to run: it only creates (or replaces) this one function. No table is created, changed or emptied.
--
-- Tension: players often leave the unit on "kg" while typing pounds, so a value above 35 is read as pounds and
-- anything else as kilograms; everything is reported in pounds.
-- A "game generated" is one match on one court in a mabar round, scored or not.

create or replace function public.admin_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  jkt date := (now() at time zone 'Asia/Jakarta')::date;
begin
  perform public.require_admin();
  return (
    with act as (
      select user_id, ended_at as at, 'diary' as f from public.plays where ended_at is not null
      union all select user_id, created_at, 'coaching' from public.coach_sessions
      union all select user_id, created_at, 'gear' from public.rackets
      union all select user_id, updated_at, 'gear' from public.rackets
      union all select user_id, created_at, 'mabar' from public.sessions where jsonb_array_length(coalesce(rounds, '[]')) > 0
      union all select user_id, finished_at, 'mabar' from public.sessions where finished_at is not null and jsonb_array_length(coalesce(rounds, '[]')) > 0),
    last as (select user_id, max(at) as last_at from act group by user_id),
    ev as (select device, event, props, created_at from public.events where created_at > now() - interval '30 days'),
    fin as (select * from public.plays where ended_at is not null),
    per_user as (select user_id, count(*) as n from fin group by user_id),
    cs as (select * from public.coach_sessions),
    rk as (select r.*,
        coalesce(r.model_id, lower(trim(r.name))) as model_key,
        coalesce(r.string_id, lower(trim(r.string_name))) as string_key,
        case when r.tension_main > 35 then round(r.tension_main) else round(r.tension_main * 2.2046) end as lbs
      from public.rackets r),
    per_owner as (select user_id, count(*) as n from rk group by user_id),
    -- Mabar sessions with their number of rounds, players and generated games.
    ss as (select s.id, s.user_id, s.mode, s.played_on, s.finished_at, s.players,
        jsonb_array_length(s.rounds) as nr, jsonb_array_length(s.players) as np,
        (select coalesce(sum(jsonb_array_length(coalesce(x.r -> 'matches', '[]'))), 0)
           from jsonb_array_elements(s.rounds) as x(r))::int as ng
      from public.sessions s),
    sr as (select * from ss where nr > 0),
    per_host as (select user_id, count(*) as n, sum(ng) as g from sr group by user_id)
    select jsonb_build_object(
      'users', jsonb_build_object(
        'total', (select count(*) from auth.users),
        'google', (select count(*) from auth.users where not coalesce(is_anonymous, false)),
        'guests', (select count(*) from auth.users where coalesce(is_anonymous, false)),
        'did', (select count(*) from last),
        'did_30d', (select count(*) from last where last_at > now() - interval '30 days'),
        'did_google', (select count(*) from last l join auth.users u on u.id = l.user_id where not coalesce(u.is_anonymous, false)),
        'levels', (select coalesce(jsonb_agg(jsonb_build_object('lv', lv, 'n', n) order by lv), '[]')
          from (select floor(self_level)::int as lv, count(*) as n from public.players
                where merged_into is null and user_id is not null and self_level is not null group by 1) z),
        'no_level', (select count(*) from public.players where merged_into is null and user_id is not null and self_level is null),
        'recent', (select coalesce(jsonb_agg(to_jsonb(z) order by z.last_at desc), '[]') from (
          select coalesce(pl.name, pr.display_name, u.raw_user_meta_data ->> 'full_name') as name, u.email,
            coalesce(u.is_anonymous, false) as guest, u.created_at as joined, l.last_at,
            (select count(*) from fin where fin.user_id = u.id) as plays,
            (select count(*) from cs where cs.user_id = u.id) as coach,
            (select count(*) from rk where rk.user_id = u.id) as rackets,
            (select count(*) from sr where sr.user_id = u.id) as mabar
          from last l join auth.users u on u.id = l.user_id
          left join public.profiles pr on pr.id = u.id
          left join lateral (select p.name from public.players p where p.user_id = u.id and p.merged_into is null limit 1) pl on true
          order by l.last_at desc limit 20) z)),
      'gear', jsonb_build_object(
        'models', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'n', n, 'players', players) order by n desc, name), '[]')
          from (select max(model_id) as id, max(name) as name, count(*) as n, count(distinct user_id) as players
                from rk group by model_key) z),
        'strings', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'type', type, 'n', n) order by n desc, name), '[]')
          from (select max(string_id) as id, max(string_name) as name, max(string_type) as type, count(*) as n
                from rk where string_name is not null group by string_key) z),
        'no_string', (select count(*) from rk where string_name is null),
        'hybrid', (select count(*) from rk where cross_name is not null and coalesce(cross_id, lower(cross_name)) is distinct from string_key),
        'gauges', (select coalesce(jsonb_agg(jsonb_build_object('g', g, 'n', n) order by n desc, g), '[]')
          from (select gauge as g, count(*) as n from rk where coalesce(gauge, '') <> '' group by gauge) z),
        'tensions', (select coalesce(jsonb_agg(jsonb_build_object('lbs', lbs, 'n', n) order by lbs), '[]')
          from (select lbs, count(*) as n from rk where lbs is not null group by lbs) z),
        'tension_n', (select count(*) from rk where lbs is not null),
        'tension_avg', (select round(avg(lbs), 1) from rk where lbs is not null),
        'tension_unit_kg', (select count(*) from rk where lbs is not null and tension_unit = 'kg'),
        'one', (select count(*) from per_owner where n = 1),
        'two', (select count(*) from per_owner where n = 2),
        'three_plus', (select count(*) from per_owner where n >= 3),
        'restrung', (select count(*) from rk where jsonb_array_length(restrings) > 0),
        'age_median', (select percentile_cont(0.5) within group (order by (jkt - strung_on)) from rk where strung_on is not null),
        'added_7d', (select count(*) from rk where created_at > now() - interval '7 days'),
        'added_30d', (select count(*) from rk where created_at > now() - interval '30 days')),
      'journal', jsonb_build_object(
        'players_30d', (select count(distinct user_id) from fin where ended_at > now() - interval '30 days'),
        'finished_30d', (select count(*) from fin where ended_at > now() - interval '30 days'),
        'once', (select count(*) from per_user where n = 1),
        'twice', (select count(*) from per_user where n = 2),
        'three_four', (select count(*) from per_user where n between 3 and 4),
        'five_plus', (select count(*) from per_user where n >= 5),
        'both', (select count(*) from per_user p where exists (select 1 from cs where cs.user_id = p.user_id)),
        'les_30d', (select count(*) from cs where created_at > now() - interval '30 days'),
        'les_players_30d', (select count(distinct user_id) from cs where created_at > now() - interval '30 days'),
        'les_homework', (select count(*) from cs where coalesce(homework, '') <> ''),
        'les_cues', (select count(*) from cs where cardinality(coalesce(cues, '{}')) > 0),
        'les_target', (select count(*) from cs where coalesce(target, '') <> ''),
        'les_pr_done', (select count(*) from cs where pr_tries > 0),
        'les_coaches', (select count(distinct lower(trim(coach))) from cs where coalesce(trim(coach), '') <> ''),
        'les_feel', (select coalesce(jsonb_agg(jsonb_build_object('feel', feel, 'n', n) order by feel desc), '[]')
          from (select feel, count(*) as n from cs where feel is not null group by feel) z),
        'les_imports_30d', (select count(*) from ev where event = 'import' and props ->> 'kind' = 'coaching')),
      'mabar', jsonb_build_object(
        'sessions', (select count(*) from ss),
        'with_rounds', (select count(*) from sr),
        'finished', (select count(*) from sr where finished_at is not null),
        'games', (select coalesce(sum(ng), 0) from sr),
        'games_7d', (select coalesce(sum(ng), 0) from sr where played_on > jkt - 7),
        'games_30d', (select coalesce(sum(ng), 0) from sr where played_on > jkt - 30),
        'rounds', (select coalesce(sum(nr), 0) from sr),
        'scored', (select count(*) from public.matches),
        'avg_players', (select round(avg(np), 1) from sr),
        'avg_rounds', (select round(avg(nr), 1) from sr),
        'avg_games', (select round(avg(ng), 1) from sr),
        'hosts', (select count(*) from per_host),
        'hosts_30d', (select count(distinct user_id) from sr where played_on > jkt - 30),
        'repeat_hosts', (select count(*) from per_host where n >= 2),
        'unique_players', (select count(distinct p ->> 'id') from sr cross join lateral jsonb_array_elements(sr.players) as p),
        'social', (select count(*) from sr where mode = 'americano'),
        'competitive', (select count(*) from sr where mode = 'mexicano'),
        'sizes', (select coalesce(jsonb_agg(jsonb_build_object('l', l, 'n', n) order by o), '[]')
          from (select case when np <= 4 then 1 when np <= 8 then 2 when np <= 12 then 3 else 4 end as o,
                  case when np <= 4 then '2–4 pemain' when np <= 8 then '5–8 pemain' when np <= 12 then '9–12 pemain' else '13+ pemain' end as l,
                  count(*) as n from sr group by 1, 2) z),
        'formats_30d', (select coalesce(jsonb_agg(jsonb_build_object('f', f, 'n', n) order by n desc), '[]')
          from (select coalesce(props ->> 'format', 'doubles') as f, count(*) as n from ev where event = 'round' group by 1) z),
        'rounds_30d', (select count(*) from ev where event = 'round'),
        'manual_30d', (select count(*) from ev where event = 'round' and props ->> 'manual' = 'true'),
        'imports_30d', (select coalesce(jsonb_agg(jsonb_build_object('source', s, 'n', n) order by n desc), '[]')
          from (select coalesce(props ->> 'source', '?') as s, count(*) as n from ev
                where event = 'import' and coalesce(props ->> 'kind', '') <> 'coaching' group by 1) z),
        'joins_30d', (select count(*) from ev where event = 'join'),
        'join_phones_30d', (select count(distinct device) from ev where event = 'join'),
        'top_hosts', (select coalesce(jsonb_agg(to_jsonb(z) order by z.games desc), '[]') from (
          select coalesce(pl.name, pr.display_name, u.raw_user_meta_data ->> 'full_name', case when u.is_anonymous then 'Tamu' end) as name,
            h.n as sessions, h.g as games
          from per_host h join auth.users u on u.id = h.user_id
          left join public.profiles pr on pr.id = u.id
          left join lateral (select p.name from public.players p where p.user_id = u.id and p.merged_into is null limit 1) pl on true
          order by h.g desc limit 8) z),
        'daily', (select jsonb_agg(jsonb_build_object('day', d.day,
            'games', (select coalesce(sum(ng), 0) from sr where sr.played_on = d.day),
            'sessions', (select count(*) from sr where sr.played_on = d.day)) order by d.day)
          from (select generate_series(jkt - 29, jkt, interval '1 day')::date as day) d))));
end;
$$;
revoke execute on function public.admin_overview() from public, anon;
grant execute on function public.admin_overview() to authenticated;
