-- ════════════════════════════════════════════════════════════════════════════
--  Conacce Afrique · mise à jour v26 : bannières comme me tv
--  (fondu coloré et textes à droite / à gauche / sans, titre souligné,
--   bouton, version large ordinateur et TV, annonces de la page TV,
--   animation et rythme réglables)
--  À coller dans Supabase › SQL Editor, puis « Run ». Sans danger si relancée.
-- ════════════════════════════════════════════════════════════════════════════

alter table public.home_banners alter column title drop not null;
alter table public.home_banners add column if not exists side     text not null default 'none';   -- right | left | none
alter table public.home_banners add column if not exists tint     text;                           -- couleur du fondu « r,g,b » tirée de l'image
alter table public.home_banners add column if not exists wide_url text;                           -- version large 1800 × 500
alter table public.home_banners add column if not exists zone     text not null default 'home';   -- home (accueil) | tv (page TV)

alter table public.home_banners drop constraint if exists home_banners_side_check;
alter table public.home_banners add constraint home_banners_side_check check (side in ('right', 'left', 'none'));
alter table public.home_banners drop constraint if exists home_banners_zone_check;
alter table public.home_banners add constraint home_banners_zone_check check (zone in ('home', 'tv'));

alter table public.home_banners drop constraint if exists home_banners_target_type_check;
alter table public.home_banners add constraint home_banners_target_type_check
  check (target_type in ('none', 'live', 'radio', 'sermon', 'work', 'url', 'ccc', 'ciu', 'kanodi', 'videos', 'contact', 'agenda', 'music'));

-- Animation des bannières (accueil) et des annonces (page TV)
alter table public.app_settings add column if not exists banner_fx    jsonb not null default '{"anim": "fade", "interval": 6, "kenburns": true}'::jsonb;
alter table public.app_settings add column if not exists tv_banner_fx jsonb not null default '{"anim": "slide", "interval": 5, "kenburns": false}'::jsonb;

select 'Conacce Afrique v26 : bannières prêtes' as resultat;
