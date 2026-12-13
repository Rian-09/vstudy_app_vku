-- Student submissions stay private until an admin approves them by publishing.
drop policy if exists documents_insert_owner on public.documents;
create policy documents_insert_owner on public.documents
  for insert to authenticated
  with check (
    public.is_admin_user()
    or (
      user_id = auth.uid()
      and is_published = false
      and (storage.foldername(file_path))[1] = auth.uid()::text
    )
  );

drop policy if exists documents_update_owner on public.documents;
create policy documents_update_owner on public.documents
  for update to authenticated
  using (
    public.is_admin_user()
    or (user_id = auth.uid() and is_published = false)
  )
  with check (
    public.is_admin_user()
    or (
      user_id = auth.uid()
      and is_published = false
      and (storage.foldername(file_path))[1] = auth.uid()::text
    )
  );
