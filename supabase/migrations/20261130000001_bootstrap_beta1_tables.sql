-- Bêta 1 : profils, suivi des imports IA, consentements, configuration à distance.
-- Sécurité : RLS activée partout ; une ligne n'est visible que par son propriétaire.
-- (Appliquée au projet « another-interval-dev », région eu-central-1, le 30/11/2026.)

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Profils (un par compte, créé automatiquement) ------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  units text not null default 'metric' check (units in ('metric', 'imperial')),
  hr_max integer check (hr_max between 80 and 240),
  hr_rest integer check (hr_rest between 20 and 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
alter table public.profiles enable row level security;

create policy "profiles_select_own" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated with check (id = (select auth.uid()));
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id) on conflict (id) do nothing;
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Imports IA : quota et coûts (aucune image n'est conservée) -----------------------------
create table public.ai_imports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  status text not null default 'started' check (status in ('started', 'succeeded', 'failed')),
  model text,
  input_tokens integer,
  output_tokens integer,
  error text,
  created_at timestamptz not null default now()
);
create index ai_imports_user_created_idx on public.ai_imports (user_id, created_at desc);
alter table public.ai_imports enable row level security;

-- Lecture seule pour l'app (afficher le quota restant) ; l'écriture se fait côté serveur uniquement.
create policy "ai_imports_select_own" on public.ai_imports
  for select to authenticated using (user_id = (select auth.uid()));

-- Consentements : historique, jamais modifié ni supprimé par l'app ------------------------
create table public.consents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  type text not null check (type in ('ai_photo_import', 'analytics')),
  version text not null,
  accepted boolean not null default true,
  created_at timestamptz not null default now()
);
create index consents_user_type_idx on public.consents (user_id, type, created_at desc);
alter table public.consents enable row level security;

create policy "consents_select_own" on public.consents
  for select to authenticated using (user_id = (select auth.uid()));
create policy "consents_insert_own" on public.consents
  for insert to authenticated with check (user_id = (select auth.uid()));

-- Configuration à distance : interrupteurs lisibles par l'app, modifiables par l'admin seulement
create table public.remote_config (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.remote_config enable row level security;

create policy "remote_config_read" on public.remote_config
  for select to anon, authenticated using (true);

create trigger remote_config_set_updated_at
  before update on public.remote_config
  for each row execute function public.set_updated_at();

insert into public.remote_config (key, value) values
  ('ai_import_enabled', 'true'::jsonb),
  ('ai_import_free_quota', '3'::jsonb);
