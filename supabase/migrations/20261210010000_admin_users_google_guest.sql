-- Admin "Pengguna" tab: tell Google accounts and guests (tamu, anonymous sign-in) apart, and count both.
-- admin_list keeps its signature; the users list takes kind 'users' (all), 'users:google' or 'users:guest',
-- and each row says whether it is a guest and what it has done (finished journal sessions, coaching notes, rackets).
CREATE OR REPLACE FUNCTION public.admin_list(kind text, q text DEFAULT ''::text, lim integer DEFAULT 50, off integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  pat text := '%' || coalesce(trim(q), '') || '%';
  n int := greatest(1, least(coalesce(lim, 50), 200));
  o int := greatest(0, coalesce(off, 0));
  res jsonb;
begin
  perform public.require_admin();
  if kind in ('users', 'users:google', 'users:guest') then
    select coalesce(jsonb_agg(r), '[]') into res from (
      select u.id, u.email, coalesce(pl.name, pr.display_name, u.raw_user_meta_data ->> 'full_name') as name,
        u.created_at, u.last_sign_in_at, pl.id as player_id, pl.code, pl.self_level, pl.photo,
        rt.score, rt.matches, (select count(*) from public.sessions s where s.user_id = u.id) as sessions,
        exists (select 1 from public.admins a where a.user_id = u.id) as admin, u.is_anonymous as guest,
        (select count(*) from public.plays p where p.user_id = u.id and p.ended_at is not null) as plays,
        (select count(*) from public.coach_sessions c where c.user_id = u.id) as coach,
        (select count(*) from public.rackets k where k.user_id = u.id) as rackets
      from auth.users u
      left join public.profiles pr on pr.id = u.id
      left join public.players pl on pl.user_id = u.id and pl.merged_into is null
      left join public.ratings rt on rt.player_id = pl.id
      where (coalesce(u.email, '') ilike pat or coalesce(pl.name, pr.display_name, u.raw_user_meta_data ->> 'full_name', '') ilike pat)
        and (kind = 'users' or u.is_anonymous = (kind = 'users:guest'))
      order by u.created_at desc limit n offset o) r;
  elsif kind = 'sessions' then
    select coalesce(jsonb_agg(r), '[]') into res from (
      select s.id, s.title, s.played_on, s.created_at, s.updated_at, s.finished_at, s.pin, s.venue, s.mode,
        jsonb_array_length(s.rounds) as rounds, jsonb_array_length(s.players) as players,
        (select count(*) from public.matches m where m.session_id = s.id) as matches,
        u.email as host_email, coalesce(pl.name, u.raw_user_meta_data ->> 'full_name') as host
      from public.sessions s
      join auth.users u on u.id = s.user_id
      left join public.players pl on pl.user_id = s.user_id and pl.merged_into is null
      where coalesce(s.title, '') ilike pat or u.email ilike pat or coalesce(pl.name, '') ilike pat or coalesce(s.pin, '') ilike pat
      order by s.created_at desc limit n offset o) r;
  elsif kind = 'players' then
    select coalesce(jsonb_agg(r), '[]') into res from (
      select p.id, p.name, p.photo, p.code, p.self_level, p.created_at, p.user_id, u.email,
        coalesce(op.name, ou.raw_user_meta_data ->> 'full_name') as owner, rt.score, rt.matches,
        case when p.kuyy_id is not null then 'Kuyy' when p.reclub_id is not null then 'Reclub' end as source
      from public.players p
      left join auth.users u on u.id = p.user_id
      left join auth.users ou on ou.id = p.owner_id
      left join public.players op on op.user_id = p.owner_id and op.merged_into is null
      left join public.ratings rt on rt.player_id = p.id
      where p.merged_into is null and (p.name ilike pat or coalesce(u.email, '') ilike pat or coalesce(p.code, '') ilike pat)
      order by p.created_at desc limit n offset o) r;
  elsif kind = 'feedback' then
    select coalesce(jsonb_agg(r), '[]') into res from (
      select f.* from public.feedback_inbox f
      where f.message ilike pat or coalesce(f.contact, '') ilike pat or coalesce(f.account_name, '') ilike pat
      limit n offset o) r;
  elsif kind = 'errors' then
    select coalesce(jsonb_agg(r), '[]') into res from (
      select e.* from public.usage_errors e where coalesce(e.message, '') ilike pat or coalesce(e.where_, '') ilike pat
      limit n offset o) r;
  elsif kind = 'log' then
    select coalesce(jsonb_agg(r), '[]') into res from (
      select l.at, l.action, l.target, l.detail, u.email as admin
      from public.admin_log l left join auth.users u on u.id = l.admin_id
      order by l.at desc limit n offset o) r;
  else
    raise exception 'Unknown list %', kind;
  end if;
  return res;
end;
$function$;

create or replace function public.admin_user_counts()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.require_admin();
  return (select jsonb_build_object(
    'google', count(*) filter (where not u.is_anonymous),
    'google_7d', count(*) filter (where not u.is_anonymous and u.created_at > now() - interval '7 days'),
    'guest', count(*) filter (where u.is_anonymous),
    'guest_7d', count(*) filter (where u.is_anonymous and u.created_at > now() - interval '7 days'),
    'guest_active', count(*) filter (where u.is_anonymous and (exists (select 1 from public.plays p where p.user_id = u.id)
      or exists (select 1 from public.coach_sessions c where c.user_id = u.id) or exists (select 1 from public.rackets k where k.user_id = u.id))))
    from auth.users u);
end $$;
revoke execute on function public.admin_user_counts() from public, anon;
grant execute on function public.admin_user_counts() to authenticated;
