-- v29 : vidéos « toujours en tête » de leur page (choisies dans la régie)
alter table public.sermons add column if not exists pinned_at timestamptz;
create index if not exists sermons_section_pinned_idx on public.sermons (section, pinned_at desc nulls last);
select 'v29 installée' as etat, count(*) filter (where pinned_at is not null) as en_tete, count(*) as videos from public.sermons;
