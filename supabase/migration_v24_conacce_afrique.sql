-- =============================================================================
--  CONACCE AFRIQUE — v24 : nouvelle appli (Accueil, TV, Radio, CCC, CIU, Kanodi, Contact)
--  * Pages vitrines CCC, CIU et Kanodi : présentation, bannière, logo, agenda, contacts.
--    Tout se modifie dans la régie (menu « Pages CCC · CIU · Kanodi »).
--  * Vidéos et photos : nouvelles rubriques « ccc » et « kanodi » (CIU existait déjà).
-- =============================================================================

-- Vidéos : rubriques CCC et Kanodi
alter table public.sermons drop constraint if exists sermons_section_check;
alter table public.sermons add constraint sermons_section_check
  check (section in ('cultes', 'conacce', 'ciu', 'ccc', 'kanodi', 'louange', 'adoration', 'audio'));

-- Photos : albums CCC et Kanodi
alter table public.gallery_photos drop constraint if exists gallery_photos_album_check;
alter table public.gallery_photos add constraint gallery_photos_album_check
  check (album in ('conacce', 'ciu', 'ccc', 'kanodi'));

-- Affiches de l'accueil : peuvent ouvrir les pages CCC, CIU ou Kanodi
alter table public.home_banners drop constraint if exists home_banners_target_type_check;
alter table public.home_banners add constraint home_banners_target_type_check
  check (target_type in ('none', 'live', 'radio', 'sermon', 'work', 'url', 'ccc', 'ciu', 'kanodi'));

-- Pages vitrines
create table if not exists public.org_pages (
  id            uuid not null default gen_random_uuid() unique,  -- identifiant pour la régie
  slug          text primary key check (slug in ('ccc', 'ciu', 'kanodi')),
  name          text not null,                 -- nom court affiché dans le menu (CCC)
  full_name     text,                          -- nom complet (ex. Conacce International University)
  tagline       text,                          -- phrase d'accroche sous le nom
  about         text,                          -- présentation (plusieurs paragraphes)
  logo_url      text,
  banner_url    text,                          -- grande image en haut de la page
  agenda        text,                          -- une ligne par rendez-vous : « Dimanche 9 h — Culte »
  phone         text,
  whatsapp      text,
  email         text,
  website       text,
  facebook      text,
  youtube       text,
  address       text,
  map_url       text,                          -- lien Google Maps (bouton « Itinéraire »)
  accent        text,                          -- couleur de la page (ex. #F9CA22), facultatif
  show_videos   boolean not null default true,
  show_gallery  boolean not null default true,
  is_published  boolean not null default true,
  updated_at    timestamptz not null default now()
);

alter table public.org_pages enable row level security;
drop policy if exists "lecture publique" on public.org_pages;
create policy "lecture publique" on public.org_pages for select to anon, authenticated using (is_published or public.is_admin());
drop policy if exists "admin écrit" on public.org_pages;
create policy "admin écrit" on public.org_pages for all to authenticated using (public.is_admin()) with check (public.is_admin());
grant select on public.org_pages to anon, authenticated;
grant insert, update, delete on public.org_pages to authenticated;

create or replace function public.org_pages_touch() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
drop trigger if exists org_pages_touch on public.org_pages;
create trigger org_pages_touch before update on public.org_pages for each row execute function public.org_pages_touch();

insert into public.org_pages (slug, name, full_name, tagline) values
  ('ccc', 'CCC', null, null),
  ('ciu', 'CIU', 'Conacce International University', null),
  ('kanodi', 'Kanodi', null, null)
on conflict (slug) do nothing;

select 'Conacce Afrique : pages CCC, CIU et Kanodi prêtes' as resultat;
