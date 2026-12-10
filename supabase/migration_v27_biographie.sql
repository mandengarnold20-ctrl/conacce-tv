-- ════════════════════════════════════════════════════════════════════════════
--  Conacce Afrique · mise à jour v27 : biographie du Général
--  (contenu de l'onglet « Général » modifiable depuis la régie,
--   et bannières qui peuvent ouvrir cette page)
--  À coller dans Supabase › SQL Editor, puis « Run ». Sans danger si relancée.
-- ════════════════════════════════════════════════════════════════════════════

-- Vide = l'appli garde la biographie d'origine livrée avec elle.
alter table public.app_settings add column if not exists bio jsonb;

alter table public.home_banners drop constraint if exists home_banners_target_type_check;
alter table public.home_banners add constraint home_banners_target_type_check
  check (target_type in ('none', 'bio', 'live', 'radio', 'sermon', 'work', 'url', 'ccc', 'ciu', 'kanodi', 'videos', 'contact', 'agenda', 'music'));

select 'Conacce Afrique v27 : biographie prête' as resultat;
