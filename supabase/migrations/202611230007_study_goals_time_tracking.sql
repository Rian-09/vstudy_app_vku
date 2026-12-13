create table if not exists public.daily_learning_goals (
  user_id uuid not null references auth.users(id) on delete cascade,
  goal_date date not null,
  goal_minutes integer not null check (goal_minutes between 30 and 240),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, goal_date)
);

alter table public.study_sessions
  add column if not exists client_event_id text,
  add column if not exists quiz_attempt_id uuid
    references public.quiz_attempts(id) on delete set null;

update public.study_sessions
set client_event_id = 'legacy-study:' || id::text
where client_event_id is null;

alter table public.study_sessions
  alter column client_event_id set not null;

create unique index if not exists study_sessions_user_client_event_uidx
  on public.study_sessions(user_id, client_event_id);

create index if not exists study_sessions_user_activity_started_idx
  on public.study_sessions(user_id, activity_type, started_at desc)
  where ended_at is not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'study_sessions_positive_interval'
      and conrelid = 'public.study_sessions'::regclass
  ) then
    alter table public.study_sessions
      add constraint study_sessions_positive_interval
      check (ended_at is null or ended_at > started_at) not valid;
  end if;
end
$$;

insert into public.study_sessions (
  user_id,
  client_event_id,
  quiz_attempt_id,
  started_at,
  ended_at,
  duration_minutes,
  activity_type
)
select
  attempt.owner_id,
  'legacy-quiz:' || attempt.id::text,
  attempt.id,
  attempt.completed_at - make_interval(secs => attempt.duration_seconds),
  attempt.completed_at,
  attempt.duration_seconds / 60,
  'quiz'
from public.quiz_attempts attempt
where attempt.completed_at is not null
  and attempt.duration_seconds > 0
  and not exists (
    select 1
    from public.study_sessions session
    where session.quiz_attempt_id = attempt.id
  )
on conflict (user_id, client_event_id) do nothing;

create table if not exists public.app_foreground_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_event_id text not null,
  started_at timestamptz not null,
  ended_at timestamptz not null,
  duration_seconds integer not null check (duration_seconds >= 0),
  created_at timestamptz not null default now(),
  constraint app_foreground_sessions_positive_interval
    check (ended_at > started_at),
  constraint app_foreground_sessions_user_event_unique
    unique (user_id, client_event_id)
);

create index if not exists app_foreground_sessions_user_started_idx
  on public.app_foreground_sessions(user_id, started_at desc);

alter table public.daily_learning_goals enable row level security;
alter table public.app_foreground_sessions enable row level security;

drop policy if exists daily_learning_goals_owner_all
  on public.daily_learning_goals;
create policy daily_learning_goals_owner_all
  on public.daily_learning_goals for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists app_foreground_sessions_owner_all
  on public.app_foreground_sessions;
create policy app_foreground_sessions_owner_all
  on public.app_foreground_sessions for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists study_sessions_owner_all on public.study_sessions;
create policy study_sessions_owner_all on public.study_sessions
  for all to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid()
    and (document_id is null or exists (
      select 1 from public.documents d
      where d.id = document_id and (d.user_id = auth.uid() or d.is_published)
    ))
    and (
      quiz_attempt_id is null
      or exists (
        select 1 from public.quiz_attempts a
        where a.id = quiz_attempt_id and a.owner_id = auth.uid()
      )
    )
  );

drop policy if exists active_user_gate_daily_learning_goals
  on public.daily_learning_goals;
create policy active_user_gate_daily_learning_goals
  on public.daily_learning_goals as restrictive for all to authenticated
  using (public.is_active_user())
  with check (public.is_active_user());

drop policy if exists active_user_gate_app_foreground_sessions
  on public.app_foreground_sessions;
create policy active_user_gate_app_foreground_sessions
  on public.app_foreground_sessions as restrictive for all to authenticated
  using (public.is_active_user())
  with check (public.is_active_user());

grant select, insert, update on public.daily_learning_goals to authenticated;
grant select, insert, update on public.app_foreground_sessions to authenticated;

notify pgrst, 'reload schema';
