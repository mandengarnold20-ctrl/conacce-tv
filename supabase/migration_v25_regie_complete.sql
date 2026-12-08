-- ════════════════════════════════════════════════════════════════════════════
--  Conacce Afrique · mise à jour v25 : une régie qui règle toute l'appli
--  (agenda et annonces, sujets de prière, verrouillage de l'appli,
--   accueil à la carte, horaires des cultes, textes de l'appli)
--  À coller dans Supabase › SQL Editor, puis « Run ». Sans danger si relancée.
-- ════════════════════════════════════════════════════════════════════════════

-- 1. Agenda et annonces
create table if not exists public.events (
  id            uuid primary key default gen_random_uuid(),
  kind          text not null default 'evenement' check (kind in ('evenement', 'annonce')),
  org           text not null default 'conacce' check (org in ('conacce', 'ccc', 'ciu', 'kanodi')),
  title         text not null check (char_length(btrim(title)) between 1 and 140),
  starts_at     timestamptz,                   -- date et heure (facultatif pour une annonce)
  ends_at       timestamptz,
  place         text,
  body          text,
  image_url     text,
  link_url      text,
  is_published  boolean not null default true,
  sort_order    integer not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index if not exists events_start_idx on public.events (starts_at);
alter table public.events enable row level security;
drop policy if exists "lecture publique" on public.events;
create policy "lecture publique" on public.events for select to anon, authenticated using (is_published or public.is_admin());
drop policy if exists "admin écrit" on public.events;
create policy "admin écrit" on public.events for all to authenticated using (public.is_admin()) with check (public.is_admin());
grant select on public.events to anon, authenticated;
grant insert, update, delete on public.events to authenticated;
drop trigger if exists events_touch on public.events;
create trigger events_touch before update on public.events for each row execute function public.org_pages_touch();

-- 2. Sujets de prière : envoyés par la page Contact, rangés à part dans la messagerie
alter table public.messages add column if not exists kind text not null default 'contact';
alter table public.messages drop constraint if exists messages_kind_check;
alter table public.messages add constraint messages_kind_check check (kind in ('contact', 'priere'));

-- 3. Réglages de l'appli modifiables depuis la régie
alter table public.app_settings add column if not exists app_lock    jsonb not null default '{"on": false}'::jsonb;  -- verrouillage
alter table public.app_settings add column if not exists home_layout jsonb;                                     -- parties de l'accueil
alter table public.app_settings add column if not exists services    jsonb not null default '[]'::jsonb;        -- horaires des cultes
alter table public.app_settings add column if not exists app_texts   jsonb not null default '{}'::jsonb;        -- textes de l'appli
insert into public.app_settings (id) values (1) on conflict (id) do nothing;

select 'Conacce Afrique v25 : agenda, prière, verrouillage, accueil et textes prêts' as resultat;
