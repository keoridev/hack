-- Demo setup for room reports. Supabase Dashboard → SQL Editor → paste → Run.
-- Free plan is enough. The policies below let anyone with the project's public
-- (anon) key read and write: fine for a 2-3 day demo with invented data,
-- not for production.

create table if not exists public.reports (
  id            uuid primary key default gen_random_uuid(),
  tab           text not null,
  name          text not null default '',
  place         text not null default '',
  category      text not null,
  text          text not null default '',
  created_at    timestamptz not null default now(),
  status        text not null default 'sent',
  has_photo     boolean not null default false,
  has_audio     boolean not null default false,
  audio_seconds int not null default 0,
  answer        text not null default ''
);

-- Added later (photos, video): safe to run again on an existing table.
alter table public.reports add column if not exists media text not null default '';

alter table public.reports enable row level security;

drop policy if exists "demo read" on public.reports;
drop policy if exists "demo insert" on public.reports;
drop policy if exists "demo update" on public.reports;
create policy "demo read"   on public.reports for select to anon using (true);
create policy "demo insert" on public.reports for insert to anon with check (true);
create policy "demo update" on public.reports for update to anon using (true) with check (true);

-- Public bucket for photos and voice messages.
insert into storage.buckets (id, name, public)
values ('report-media', 'report-media', true)
on conflict (id) do nothing;

drop policy if exists "demo media insert" on storage.objects;
drop policy if exists "demo media read" on storage.objects;
drop policy if exists "demo media update" on storage.objects;
create policy "demo media insert" on storage.objects for insert to anon with check (bucket_id = 'report-media');
create policy "demo media update" on storage.objects for update to anon using (bucket_id = 'report-media') with check (bucket_id = 'report-media');
create policy "demo media read"   on storage.objects for select to anon using (bucket_id = 'report-media');
