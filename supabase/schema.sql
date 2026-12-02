-- Sage database. Run once in the Supabase SQL Editor (New query -> paste -> Run).

create table if not exists public.entries (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  client_id   text not null,            -- id made on the device, so syncing twice never duplicates
  date        text not null,            -- the writer's local day, YYYY-MM-DD (drives the streak)
  prompt      text not null,
  kind        text,
  len         text,
  words       int  not null default 0,
  text        text not null,
  created_at  timestamptz not null default now(),
  unique (user_id, client_id),
  constraint text_size check (char_length(text) <= 100000)
);

create index if not exists entries_user_date on public.entries (user_id, date);

-- Only the writer can see or change their own writing.
alter table public.entries enable row level security;

drop policy if exists "read own"   on public.entries;
drop policy if exists "add own"    on public.entries;
drop policy if exists "edit own"   on public.entries;
drop policy if exists "remove own" on public.entries;

create policy "read own"   on public.entries for select to authenticated using (user_id = (select auth.uid()));
create policy "add own"    on public.entries for insert to authenticated with check (user_id = (select auth.uid()));
create policy "edit own"   on public.entries for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "remove own" on public.entries for delete to authenticated using (user_id = (select auth.uid()));

-- Lets a signed-in person delete their own account and all their writing (Apple requires this).
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
