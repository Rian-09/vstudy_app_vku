alter table public.quizzes
  add column if not exists review_status text,
  add column if not exists submitted_at timestamptz,
  add column if not exists reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists reviewed_at timestamptz,
  add column if not exists rejection_note text,
  add column if not exists source_type text not null default 'uploaded',
  add column if not exists source_document_id uuid references public.documents(id) on delete set null;

update public.quizzes
   set review_status = case
     when is_published then 'approved'
     else 'private'
   end
 where review_status is null;

alter table public.quizzes
  alter column review_status set default 'private',
  alter column review_status set not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
     where conrelid = 'public.quizzes'::regclass
       and conname = 'quizzes_review_status_check'
  ) then
    alter table public.quizzes add constraint quizzes_review_status_check
      check (review_status in ('private', 'pending', 'approved', 'rejected'));
  end if;
end;
$$;
do $$
begin
  if not exists (select 1 from pg_constraint where conrelid='public.quizzes'::regclass and conname='quizzes_source_type_check') then
    alter table public.quizzes add constraint quizzes_source_type_check check (source_type in ('favorite_document','uploaded'));
  end if;
end;
$$;

create index if not exists quizzes_owner_status_created_idx
  on public.quizzes(created_by, review_status, created_at desc);
create index if not exists quizzes_pending_submitted_idx
  on public.quizzes(submitted_at desc) where review_status = 'pending';

drop policy if exists quizzes_read_published on public.quizzes;
create policy quizzes_read_published_owner on public.quizzes for select to authenticated
using (is_published or created_by = auth.uid() or public.is_admin_user());

drop policy if exists quizzes_admin_insert on public.quizzes;
create policy quizzes_admin_insert on public.quizzes for insert to authenticated
with check (public.is_admin_user());
drop policy if exists quizzes_creator_insert on public.quizzes;

drop policy if exists quizzes_admin_update on public.quizzes;
create policy quizzes_admin_update on public.quizzes for update to authenticated
using (public.is_admin_user()) with check (public.is_admin_user());
drop policy if exists quizzes_creator_update on public.quizzes;

drop policy if exists quiz_questions_read_published on public.quiz_questions;
create policy quiz_questions_read_published_owner on public.quiz_questions for select to authenticated
using (exists (
  select 1 from public.quizzes q where q.id = quiz_id
   and (q.is_published or q.created_by = auth.uid() or public.is_admin_user())
));
drop policy if exists quiz_options_read_published on public.quiz_options;
create policy quiz_options_read_published_owner on public.quiz_options for select to authenticated
using (exists (
  select 1 from public.quiz_questions qq join public.quizzes q on q.id = qq.quiz_id
   where qq.id = question_id
     and (q.is_published or q.created_by = auth.uid() or public.is_admin_user())
));

create or replace function public.user_save_quiz(
  p_quiz_id uuid,
  p_subject_id uuid,
  p_title text,
  p_description text,
  p_duration_minutes integer,
  p_mode text,
  p_source_type text,
  p_source_document_id uuid,
  p_questions jsonb
) returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_quiz_id uuid;
  v_question jsonb;
  v_option jsonb;
  v_question_id uuid;
  v_order integer := 0;
  v_correct_count integer;
begin
  if auth.uid() is null or not coalesce(public.is_active_user(), false) then
    raise exception 'Active authenticated user required';
  end if;
  if nullif(trim(p_title), '') is null then raise exception 'Quiz title is required'; end if;
  if not exists (select 1 from public.subjects where id = p_subject_id and is_active) then
    raise exception 'An active subject is required';
  end if;
  if p_duration_minutes is null or p_duration_minutes <= 0 then raise exception 'Quiz duration must be positive'; end if;
  if p_mode not in ('practice', 'exam') then raise exception 'Invalid quiz mode'; end if;
  if p_source_type is null or p_source_type not in ('favorite_document', 'uploaded') then raise exception 'Invalid quiz source'; end if;
  if p_source_type = 'favorite_document' and not exists (
    select 1 from public.document_progress dp join public.documents d on d.id=dp.document_id
     where dp.owner_id=auth.uid() and dp.document_id=p_source_document_id and dp.is_saved
  ) then raise exception 'Selected document is not in the learner favorites'; end if;
  if jsonb_typeof(p_questions) is distinct from 'array'
     or jsonb_array_length(p_questions) < 1 or jsonb_array_length(p_questions) > 100 then
    raise exception 'Question count must be between 1 and 100';
  end if;

  if p_quiz_id is null then
    insert into public.quizzes(subject_id, title, description, duration_minutes, mode, created_by, is_published, review_status, source_type, source_document_id)
    values (p_subject_id, trim(p_title), coalesce(p_description, ''), p_duration_minutes, p_mode, auth.uid(), false, 'private', p_source_type, p_source_document_id)
    returning id into v_quiz_id;
  else
    select id into v_quiz_id from public.quizzes
     where id = p_quiz_id and created_by = auth.uid()
       and review_status in ('private', 'rejected') and not is_published
     for update;
    if not found then raise exception 'Quiz is unavailable or cannot be edited'; end if;
    if exists (select 1 from public.quiz_attempts where quiz_id = v_quiz_id) then
      raise exception 'Quiz with attempts cannot be replaced';
    end if;
    update public.quizzes set subject_id = p_subject_id, title = trim(p_title),
      description = coalesce(p_description, ''), duration_minutes = p_duration_minutes,
      mode = p_mode, review_status = 'private', submitted_at = null,
      reviewed_by = null, reviewed_at = null, rejection_note = null
      ,source_type = p_source_type, source_document_id = p_source_document_id
     where id = v_quiz_id;
    delete from public.quiz_questions where quiz_id = v_quiz_id;
  end if;

  for v_question in select value from jsonb_array_elements(p_questions) loop
    if nullif(trim(v_question->>'questionText'), '') is null
       or jsonb_typeof(v_question->'options') is distinct from 'array'
       or jsonb_array_length(v_question->'options') <> 4
       or (v_question->>'correctIndex') !~ '^[0-3]$' then
      raise exception 'Invalid multiple-choice question';
    end if;
    insert into public.quiz_questions(quiz_id, question_text, explanation, sort_order)
    values (v_quiz_id, trim(v_question->>'questionText'), coalesce(v_question->>'explanation', ''), v_order)
    returning id into v_question_id;
    v_correct_count := 0;
    for v_option in select value from jsonb_array_elements(v_question->'options') with ordinality as o(value, idx) loop
      if jsonb_typeof(v_option) is distinct from 'string' or nullif(trim(v_option #>> '{}'), '') is null then
        raise exception 'Options cannot be empty';
      end if;
      insert into public.quiz_options(question_id, option_text, option_index, is_correct)
      values (v_question_id, trim(v_option #>> '{}'), (select count(*) from public.quiz_options where question_id = v_question_id),
        (select count(*) from public.quiz_options where question_id = v_question_id) = (v_question->>'correctIndex')::integer);
    end loop;
    v_order := v_order + 1;
  end loop;
  insert into public.admin_audit_logs(actor_id, action, details)
  values (auth.uid(), case when p_quiz_id is null then 'quiz.user_saved' else 'quiz.user_updated' end,
    jsonb_build_object('quiz_id', v_quiz_id, 'question_count', jsonb_array_length(p_questions)));
  return v_quiz_id;
end;
$$;

create or replace function public.user_submit_quiz(p_quiz_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or not coalesce(public.is_active_user(), false) then
    raise exception 'Active authenticated user required';
  end if;
  update public.quizzes q set review_status = 'pending', submitted_at = now(),
    rejection_note = null, reviewed_by = null, reviewed_at = null
   where q.id = p_quiz_id and q.created_by = auth.uid()
     and q.review_status in ('private', 'rejected') and not q.is_published
     and exists (select 1 from public.subjects s where s.id = q.subject_id and s.is_active)
     and exists (select 1 from public.quiz_questions qq where qq.quiz_id = q.id)
     and not exists (
       select 1 from public.quiz_questions qq where qq.quiz_id = q.id
        and ((select count(*) from public.quiz_options qo where qo.question_id = qq.id) <> 4
          or (select count(*) from public.quiz_options qo where qo.question_id = qq.id and qo.is_correct) <> 1)
     );
  if not found then raise exception 'Quiz is not eligible for review'; end if;
  insert into public.admin_audit_logs(actor_id, action, details)
  values (auth.uid(), 'quiz.submitted', jsonb_build_object('quiz_id', p_quiz_id));
end;
$$;

create or replace function public.user_withdraw_quiz(p_quiz_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or not coalesce(public.is_active_user(), false) then
    raise exception 'Active authenticated user required';
  end if;
  update public.quizzes set review_status = 'private', submitted_at = null
   where id = p_quiz_id and created_by = auth.uid() and review_status = 'pending' and not is_published;
  if not found then raise exception 'Pending quiz not found'; end if;
  insert into public.admin_audit_logs(actor_id, action, details)
  values (auth.uid(), 'quiz.withdrawn', jsonb_build_object('quiz_id', p_quiz_id));
end;
$$;

create or replace function public.user_delete_quiz(p_quiz_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or not coalesce(public.is_active_user(), false) then
    raise exception 'Active authenticated user required';
  end if;
  delete from public.quizzes q
   where q.id = p_quiz_id and q.created_by = auth.uid()
     and q.review_status in ('private', 'rejected') and not q.is_published
     and not exists (select 1 from public.quiz_attempts qa where qa.quiz_id = q.id);
  if not found then raise exception 'Quiz cannot be deleted'; end if;
  insert into public.admin_audit_logs(actor_id, action, details)
  values (auth.uid(), 'quiz.user_deleted', jsonb_build_object('quiz_id', p_quiz_id));
end;
$$;

create or replace function public.admin_review_user_quiz(p_quiz_id uuid, p_approve boolean, p_note text default null)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare v_status text;
begin
  if auth.uid() is null or not public.is_admin_user() then raise exception 'Administrator access required'; end if;
  v_status := case when p_approve then 'approved' else 'rejected' end;
  update public.quizzes set review_status = v_status, is_published = p_approve,
    reviewed_by = auth.uid(), reviewed_at = now(), rejection_note = case when p_approve then null else nullif(trim(p_note), '') end
   where id = p_quiz_id and review_status = 'pending' and not is_published;
  if not found then raise exception 'Pending quiz not found'; end if;
  insert into public.admin_audit_logs(actor_id, action, details)
  values (auth.uid(), case when p_approve then 'quiz.approved' else 'quiz.rejected' end,
    jsonb_build_object('quiz_id', p_quiz_id, 'rejection_note', nullif(trim(p_note), '')));
end;
$$;

revoke all on function public.user_save_quiz(uuid, uuid, text, text, integer, text, text, uuid, jsonb) from public;
revoke all on function public.user_submit_quiz(uuid) from public;
revoke all on function public.user_withdraw_quiz(uuid) from public;
revoke all on function public.user_delete_quiz(uuid) from public;
revoke all on function public.admin_review_user_quiz(uuid, boolean, text) from public;
grant execute on function public.user_save_quiz(uuid, uuid, text, text, integer, text, text, uuid, jsonb) to authenticated;
grant execute on function public.user_submit_quiz(uuid) to authenticated;
grant execute on function public.user_withdraw_quiz(uuid) to authenticated;
grant execute on function public.user_delete_quiz(uuid) to authenticated;
grant execute on function public.admin_review_user_quiz(uuid, boolean, text) to authenticated;
