alter table public.documents
  add column if not exists deleted_at timestamptz;

alter table public.document_progress
  add column if not exists document_title_snapshot text,
  add column if not exists document_subject_snapshot text,
  add column if not exists document_category_snapshot text;

update public.document_progress as library
set document_title_snapshot = coalesce(library.document_title_snapshot, document.title),
    document_subject_snapshot = coalesce(
      library.document_subject_snapshot,
      subject.name,
      'Chưa phân loại'
    ),
    document_category_snapshot = coalesce(
      library.document_category_snapshot,
      document.category,
      'course'
    )
from public.documents as document
left join public.subjects as subject on subject.id = document.subject_id
where library.document_id = document.id
  and (
    library.document_title_snapshot is null
    or library.document_subject_snapshot is null
    or library.document_category_snapshot is null
  );

update public.document_progress
set document_title_snapshot = coalesce(document_title_snapshot, 'Tài liệu không còn khả dụng'),
    document_subject_snapshot = coalesce(document_subject_snapshot, 'Chưa phân loại'),
    document_category_snapshot = coalesce(document_category_snapshot, 'course')
where document_title_snapshot is null
   or document_subject_snapshot is null
   or document_category_snapshot is null;

alter table public.document_progress
  alter column document_title_snapshot set not null,
  alter column document_subject_snapshot set not null,
  alter column document_category_snapshot set not null;

drop policy if exists documents_read_owner_or_published on public.documents;
create policy documents_read_owner_or_published on public.documents
  for select to authenticated
  using (
    public.is_admin_user()
    or (
      deleted_at is null
      and (user_id = auth.uid() or is_published)
    )
  );

drop policy if exists documents_delete_owner on public.documents;
drop policy if exists documents_admin_delete on public.documents;
drop policy if exists documents_prevent_hard_delete on public.documents;
create policy documents_prevent_hard_delete on public.documents
  for delete to authenticated
  using (false);

create or replace function public.save_reading_progress(
  p_document_id uuid,
  p_current_page integer,
  p_total_pages integer,
  p_saved_at timestamptz
)
returns public.reading_progress
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_saved_at timestamptz := p_saved_at;
  v_total_pages integer := greatest(coalesce(p_total_pages, 0), 0);
  v_current_page integer;
  v_percent numeric(5, 2);
  v_is_finished boolean;
  v_result public.reading_progress;
begin
  if v_user_id is null then
    raise exception 'Authentication is required to save reading progress'
      using errcode = '28000';
  end if;

  if p_document_id is null or p_current_page is null or p_total_pages is null or p_saved_at is null then
    raise exception 'Document, page values, and save timestamp are required'
      using errcode = '22004';
  end if;

  if p_current_page < 0 or p_total_pages < 0 then
    raise exception 'Page values cannot be negative'
      using errcode = '22023';
  end if;

  if not exists (
    select 1
    from public.documents as document
    where document.id = p_document_id
      and document.deleted_at is null
      and (document.user_id = v_user_id or document.is_published)
  ) then
    raise exception 'Document is unavailable to this account'
      using errcode = '42501';
  end if;

  v_current_page := case
    when v_total_pages > 0 then least(p_current_page, v_total_pages)
    else p_current_page
  end;
  v_percent := case
    when v_total_pages > 0
      then round((v_current_page::numeric * 100) / v_total_pages, 2)
    else 0
  end;
  v_is_finished := v_total_pages > 0 and v_current_page >= v_total_pages;
  if v_saved_at > now() + interval '5 minutes' then
    v_saved_at := now();
  end if;

  insert into public.reading_progress as current_progress (
    user_id,
    document_id,
    current_page,
    total_pages,
    percent,
    is_finished,
    last_opened_at
  ) values (
    v_user_id,
    p_document_id,
    v_current_page,
    v_total_pages,
    v_percent,
    v_is_finished,
    v_saved_at
  )
  on conflict (user_id, document_id) do update
  set current_page = excluded.current_page,
      total_pages = excluded.total_pages,
      percent = excluded.percent,
      is_finished = excluded.is_finished,
      last_opened_at = excluded.last_opened_at
  where (current_progress.last_opened_at, current_progress.current_page)
    < (excluded.last_opened_at, excluded.current_page)
  returning current_progress.* into v_result;

  if not found then
    select * into v_result
    from public.reading_progress
    where user_id = v_user_id and document_id = p_document_id;
  end if;

  return v_result;
end;
$$;

revoke all on function public.save_reading_progress(uuid, integer, integer, timestamptz)
  from public;
grant execute on function public.save_reading_progress(uuid, integer, integer, timestamptz)
  to authenticated;

notify pgrst, 'reload schema';
