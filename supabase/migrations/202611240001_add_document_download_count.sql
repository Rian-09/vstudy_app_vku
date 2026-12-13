alter table public.documents
  add column if not exists download_count integer not null default 0
  check (download_count >= 0);

create or replace function public.increment_document_download_count(
  p_document_id uuid
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  updated_count integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  update public.documents
     set download_count = download_count + 1
   where id = p_document_id
     and is_published = true
  returning download_count into updated_count;

  if updated_count is null then
    raise exception 'Published document not found';
  end if;

  return updated_count;
end;
$$;

revoke all on function public.increment_document_download_count(uuid) from public;
grant execute on function public.increment_document_download_count(uuid) to authenticated;

create or replace function public.set_published_document_page_count(
  p_document_id uuid,
  p_page_count integer
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  stored_count integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if p_page_count is null or p_page_count < 1 then
    raise exception 'Page count must be positive';
  end if;

  update public.documents
     set page_count = case
       when page_count is null or page_count < 1 then p_page_count
       else page_count
     end
   where id = p_document_id
     and is_published = true
  returning page_count into stored_count;

  if stored_count is null then
    raise exception 'Published document not found';
  end if;
  return stored_count;
end;
$$;

revoke all on function public.set_published_document_page_count(uuid, integer) from public;
grant execute on function public.set_published_document_page_count(uuid, integer) to authenticated;
