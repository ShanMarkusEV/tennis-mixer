-- "You're improving faster than N other players": the signed-in player's level change over the last 7 days,
-- next to how the other players did in the 7 days before that. Read only, and it gives counts only: no names,
-- no ids and no levels of anyone else.
--   gain   my level change (1–10 scale) over the last 7 days, diary and mabar together; null without a player record
--   others other players who had a rated game in the 7 days before that
--   beat   how many of those my gain is higher than
-- Days are Jakarta days, like the ratings replay.
create function public.my_level_week()
returns json
language sql
stable
security definer
set search_path = ''
as $$
  with me as (
    select id from public.players where user_id = (select auth.uid()) and merged_into is null limit 1
  ), today as (
    select (now() at time zone 'Asia/Jakarta')::date d
  ), ev as (
    select mr.player_id, m.played_on as day, mr.after - mr.before as delta
      from public.match_ratings mr join public.matches m on m.id = mr.match_id
    union all
    select pr.player_id, (pl.started_at at time zone 'Asia/Jakarta')::date, pr.after - pr.before
      from public.play_ratings pr join public.plays pl on pl.id = pr.play_id
  ), mine as (
    select sum(ev.delta) / 100 as gain from ev, today
    where ev.player_id = (select id from me) and ev.day > today.d - 7
  ), prev as (
    select ev.player_id, sum(ev.delta) / 100 as gain from ev, today
    where ev.player_id is distinct from (select id from me) and ev.day > today.d - 14 and ev.day <= today.d - 7
    group by ev.player_id
  )
  select json_build_object(
    'gain', case when (select id from me) is null then null else round(coalesce((select gain from mine), 0), 2) end,
    'others', (select count(*) from prev),
    'beat', (select count(*) from prev where prev.gain < coalesce((select gain from mine), 0)));
$$;
revoke execute on function public.my_level_week() from public, anon;
grant execute on function public.my_level_week() to authenticated;
