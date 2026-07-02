-- FitQuest: player_state table + row-level security.
-- Paste into the Supabase SQL editor (Dashboard -> SQL Editor -> New query).
--
-- One row per player. The whole RemoteSnapshot travels as a single jsonb
-- column (the app owns the shape; the server never needs to peek inside),
-- with updated_at mirrored into a real column for last-write-wins checks
-- and server-side inspection.

create table if not exists public.player_state (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  snapshot   jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.player_state enable row level security;

-- Players can only touch their own row.
create policy "player_state_select_own"
  on public.player_state for select
  using (auth.uid() = user_id);

create policy "player_state_insert_own"
  on public.player_state for insert
  with check (auth.uid() = user_id);

create policy "player_state_update_own"
  on public.player_state for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "player_state_delete_own"
  on public.player_state for delete
  using (auth.uid() = user_id);
