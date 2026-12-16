-- v30 : commentaires sous chaque vidéo + pays détecté automatiquement d'après la connexion (rien à choisir)
alter table public.wall_comments add column if not exists sermon_id uuid references public.sermons(id) on delete cascade;
create index if not exists wall_comments_sermon_idx on public.wall_comments (sermon_id, created_at desc);

-- Le pays vient de la connexion internet de la personne (en-tête Cloudflare « cf-ipcountry »).
-- L'adresse IP elle-même n'est pas enregistrée.
create or replace function public.set_country_from_request()
returns trigger language plpgsql as $$
declare c text := '';
begin
  begin
    c := upper(coalesce(current_setting('request.headers', true)::json->>'cf-ipcountry', ''));
  exception when others then c := '';
  end;
  if c ~ '^[A-Z]{2}$' and c not in ('XX', 'T1') then
    if tg_table_name = 'messages' and new.country_code is distinct from c then
      new.country_name := null;
    end if;
    new.country_code := c;
  end if;
  return new;
end $$;

drop trigger if exists a_set_country on public.wall_comments;
create trigger a_set_country before insert on public.wall_comments
  for each row execute function public.set_country_from_request();
drop trigger if exists a_set_country on public.messages;
create trigger a_set_country before insert on public.messages
  for each row execute function public.set_country_from_request();

select 'v30 installée' as etat,
       (select count(*) from public.wall_comments where sermon_id is not null) as commentaires_videos;
