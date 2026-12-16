create table if not exists public.schedule_changes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  gmail_message_id text not null,
  type text not null check (type in ('cancel', 'makeup', 'room_change', 'time_change', 'exam', 'other')),
  subject text not null default '',
  original_date date,
  new_date date,
  slot text not null default '',
  room text not null default '',
  reason text not null default '',
  confidence double precision not null check (confidence >= 0 and confidence <= 1),
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'rejected')),
  created_at timestamptz not null default now(),
  constraint schedule_changes_user_gmail_message_unique unique (user_id, gmail_message_id)
);

create index if not exists schedule_changes_user_status_created_idx
  on public.schedule_changes (user_id, status, created_at desc);

alter table public.schedule_changes enable row level security;

create policy "Users can view their own schedule changes"
  on public.schedule_changes for select
  using (user_id = auth.uid());

create policy "Users can create their own schedule changes"
  on public.schedule_changes for insert
  with check (user_id = auth.uid());

create policy "Users can update their own schedule changes"
  on public.schedule_changes for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "Users can delete their own schedule changes"
  on public.schedule_changes for delete
  using (user_id = auth.uid());

create table if not exists public.calendar_sync_map (
  user_id uuid not null references auth.users(id) on delete cascade,
  local_event_id text not null,
  google_event_id text not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, local_event_id),
  constraint calendar_sync_map_user_google_event_unique unique (user_id, google_event_id)
);

alter table public.calendar_sync_map enable row level security;

create policy "Users can view their own calendar sync mappings"
  on public.calendar_sync_map for select
  using (user_id = auth.uid());

create policy "Users can create their own calendar sync mappings"
  on public.calendar_sync_map for insert
  with check (user_id = auth.uid());

create policy "Users can update their own calendar sync mappings"
  on public.calendar_sync_map for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "Users can delete their own calendar sync mappings"
  on public.calendar_sync_map for delete
  using (user_id = auth.uid());
