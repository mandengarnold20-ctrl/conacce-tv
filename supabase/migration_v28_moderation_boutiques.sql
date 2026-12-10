-- ═══════════════════════════════════════════════════════════════════
--  v28 — Commentaires conformes aux règles de Google Play et de l'App Store
--  • Filtre automatique : mots interdits et liens refusés à l'envoi
--  • Signalement : chaque personne peut signaler un commentaire ;
--    à 3 signalements, il est masqué automatiquement en attendant la régie
--  • Bannissement : la régie peut empêcher un appareil de publier
--  Le script peut être relancé sans risque.
-- ═══════════════════════════════════════════════════════════════════

-- Nombre de signalements reçus par un commentaire.
alter table public.wall_comments add column if not exists report_count int not null default 0;

-- Texte sans majuscules ni accents, pour comparer les mots.
create or replace function public.norm_text(t text)
returns text language sql immutable as $$
  select translate(lower(coalesce(t, '')), 'àáâäãåçéèêëíìîïñóòôöõúùûüýÿœæ', 'aaaaaaceeeeiiiinooooouuuuyyoa')
$$;

-- ─── Mots interdits (modifiables dans la régie) ───
create table if not exists public.blocked_words (
  word       text primary key check (word ~ '^[a-z ]{2,40}$'),
  created_at timestamptz not null default now()
);
alter table public.blocked_words enable row level security;
drop policy if exists "mots : admin" on public.blocked_words;
create policy "mots : admin" on public.blocked_words for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
grant select, insert, delete on public.blocked_words to authenticated;

insert into public.blocked_words (word) values
  ('connard'), ('connasse'), ('conne'), ('salope'), ('salaud'), ('pute'), ('putain'), ('pouffiasse'),
  ('encule'), ('enculer'), ('enculee'), ('batard'), ('nique'), ('niquer'), ('ntm'), ('fdp'),
  ('fils de pute'), ('pede'), ('tapette'), ('gouine'), ('bite'), ('couille'), ('couilles'),
  ('chatte'), ('branleur'), ('branler'), ('porno'), ('pornographie'), ('xxx'), ('merde'),
  ('negro'), ('negre'), ('sale noir'), ('sale blanc'), ('sale arabe'), ('macaque'), ('bougnoule'),
  ('fuck'), ('fucking'), ('motherfucker'), ('shit'), ('bitch'), ('asshole'), ('dick'), ('pussy'),
  ('nigger'), ('nigga'), ('whore'), ('slut'), ('porn'), ('nude'), ('nudes'), ('sexy'),
  ('je vais te tuer'), ('on va te tuer'), ('suicide toi')
on conflict do nothing;

-- ─── Appareils bannis par la régie ───
create table if not exists public.banned_visitors (
  visitor_id uuid primary key,
  name       text,
  reason     text,
  created_at timestamptz not null default now()
);
alter table public.banned_visitors enable row level security;
drop policy if exists "bannis : admin" on public.banned_visitors;
create policy "bannis : admin" on public.banned_visitors for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
grant select, insert, delete on public.banned_visitors to authenticated;

-- ─── Contrôle à l'envoi d'un commentaire ───
create or replace function public.wall_comments_guard()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  txt text := ' ' || public.norm_text(new.name) || ' ' || public.norm_text(new.body) || ' ';
begin
  new.created_at := now();
  new.is_hidden := false;
  new.report_count := 0;
  if new.visitor_id is not null and exists (select 1 from banned_visitors b where b.visitor_id = new.visitor_id) then
    raise exception 'Vous ne pouvez plus publier de commentaires.';
  end if;
  if txt ~ '(https?://|www\.|\.com\M|\.net\M|\.org\M)' then
    raise exception 'Les liens ne sont pas autorisés dans les commentaires.';
  end if;
  if exists (select 1 from blocked_words w where txt ~ ('\m' || w.word || '\M')) then
    raise exception 'Votre message contient des mots non autorisés.';
  end if;
  if new.visitor_id is not null and exists (
    select 1 from wall_comments where visitor_id = new.visitor_id and created_at > now() - interval '10 seconds'
  ) then
    raise exception 'Patientez quelques secondes avant un nouveau message.';
  end if;
  return new;
end $$;
drop trigger if exists wall_comments_guard on public.wall_comments;
create trigger wall_comments_guard before insert on public.wall_comments
  for each row execute function public.wall_comments_guard();

-- ─── Signalements ───
create table if not exists public.comment_reports (
  id         uuid primary key default gen_random_uuid(),
  comment_id uuid not null references public.wall_comments(id) on delete cascade,
  visitor_id uuid not null,
  reason     text check (reason is null or char_length(reason) <= 200),
  created_at timestamptz not null default now(),
  unique (comment_id, visitor_id)
);
alter table public.comment_reports enable row level security;
drop policy if exists "signalements : admin" on public.comment_reports;
create policy "signalements : admin" on public.comment_reports for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
grant select, delete on public.comment_reports to authenticated;

-- Signaler un commentaire depuis l'appli (sans compte). À 3 signalements, il est masqué.
create or replace function public.report_comment(p_comment uuid, p_visitor uuid, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if p_comment is null or p_visitor is null then return; end if;
  insert into comment_reports (comment_id, visitor_id, reason)
  values (p_comment, p_visitor, left(nullif(btrim(p_reason), ''), 200))
  on conflict (comment_id, visitor_id) do nothing;
  if not found then return; end if;
  update wall_comments
     set report_count = report_count + 1,
         is_hidden = is_hidden or report_count + 1 >= 3
   where id = p_comment
  returning report_count into n;
end $$;
grant execute on function public.report_comment(uuid, uuid, text) to anon, authenticated;

-- Régie : bannir un appareil et effacer tous ses commentaires.
create or replace function public.ban_visitor(p_visitor uuid, p_name text default null, p_reason text default null)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not public.is_admin() then raise exception 'Réservé à la régie.'; end if;
  insert into banned_visitors (visitor_id, name, reason) values (p_visitor, p_name, p_reason)
  on conflict (visitor_id) do update set reason = excluded.reason;
  delete from wall_comments where visitor_id = p_visitor;
  get diagnostics n = row_count;
  return n;
end $$;
grant execute on function public.ban_visitor(uuid, text, text) to authenticated;

select 'v28 installée' as etat,
       (select count(*) from blocked_words) as mots_interdits,
       (select count(*) from banned_visitors) as bannis;
