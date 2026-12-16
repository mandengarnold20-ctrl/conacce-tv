-- v31 : pays proposé automatiquement d'après la connexion, mais la personne peut le changer à la main
-- Pays de la connexion en cours (pour pré-remplir le choix dans l'appli).
create or replace function public.request_country()
returns text language plpgsql stable as $$
declare c text := '';
begin
  begin
    c := upper(coalesce(current_setting('request.headers', true)::json->>'cf-ipcountry', ''));
  exception when others then c := '';
  end;
  return case when c ~ '^[A-Z]{2}$' and c not in ('XX', 'T1') then c end;
end $$;
grant execute on function public.request_country() to anon, authenticated;

-- À l'envoi : si la personne a choisi un pays, on le garde ; sinon on met celui de sa connexion.
create or replace function public.set_country_from_request()
returns trigger language plpgsql as $$
declare c text := public.request_country();
begin
  if new.country_code is null and c is not null then
    new.country_code := c;
  end if;
  return new;
end $$;

select 'v31 installée' as etat;
