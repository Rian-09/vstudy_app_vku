begin;

select plan(12);

insert into auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  ('a1000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'library-a@example.test', '', now(), '{}', '{}', now(), now()),
  ('b1000000-0000-4000-8000-000000000002', 'authenticated', 'authenticated', 'library-b@example.test', '', now(), '{}', '{}', now(), now());

insert into public.documents (
  id, title, category, file_path, file_type, page_count, is_published, user_id
)
values
  ('d1000000-0000-4000-8000-000000000001', 'A private document', 'course', 'a1000000-0000-4000-8000-000000000001/private.pdf', 'pdf', 10, false, 'a1000000-0000-4000-8000-000000000001'),
  ('d1000000-0000-4000-8000-000000000002', 'B private document', 'course', 'b1000000-0000-4000-8000-000000000002/private.pdf', 'pdf', 10, false, 'b1000000-0000-4000-8000-000000000002');

insert into public.document_progress (
  owner_id, document_id, is_saved, is_downloaded,
  document_title_snapshot, document_subject_snapshot,
  document_category_snapshot
)
values
  ('a1000000-0000-4000-8000-000000000001', 'd1000000-0000-4000-8000-000000000001', true, false, 'A private document', 'Triết học', 'course'),
  ('b1000000-0000-4000-8000-000000000002', 'd1000000-0000-4000-8000-000000000002', true, false, 'B private document', 'Triết học', 'course');

insert into public.reading_progress (user_id, document_id, current_page, total_pages, percent)
values
  ('a1000000-0000-4000-8000-000000000001', 'd1000000-0000-4000-8000-000000000001', 2, 10, 20),
  ('b1000000-0000-4000-8000-000000000002', 'd1000000-0000-4000-8000-000000000002', 3, 10, 30);

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a1000000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claims', '{"sub":"a1000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

select is(
  (select count(*) from public.document_progress)::integer,
  1,
  'account A reads only its library state'
);
select is(
  (select count(*) from public.reading_progress)::integer,
  1,
  'account A reads only its reading progress'
);
select is(
  (select count(*) from public.documents where id = 'd1000000-0000-4000-8000-000000000002')::integer,
  0,
  'account A cannot read account B private document'
);

update public.document_progress
set is_saved = false
where owner_id = 'b1000000-0000-4000-8000-000000000002';
select is(
  (select is_saved from public.document_progress where owner_id = 'b1000000-0000-4000-8000-000000000002'),
  true,
  'account A cannot mutate account B library state'
);

delete from public.document_progress
where owner_id = 'b1000000-0000-4000-8000-000000000002';
select is(
  (select count(*) from public.document_progress where owner_id = 'b1000000-0000-4000-8000-000000000002')::integer,
  1,
  'account A cannot delete account B library state'
);

select public.save_reading_progress(
  'd1000000-0000-4000-8000-000000000001', 8, 10, now() - interval '1 minute'
);
select public.save_reading_progress(
  'd1000000-0000-4000-8000-000000000001', 4, 10, now() - interval '2 minutes'
);
select is(
  (select current_page from public.reading_progress where user_id = auth.uid() and document_id = 'd1000000-0000-4000-8000-000000000001'),
  8,
  'stale progress saves cannot overwrite a newer saved page'
);

select public.save_reading_progress(
  'd1000000-0000-4000-8000-000000000001',
  9,
  10,
  (select last_opened_at from public.reading_progress where user_id = auth.uid() and document_id = 'd1000000-0000-4000-8000-000000000001')
);
select is(
  (select current_page from public.reading_progress where user_id = auth.uid() and document_id = 'd1000000-0000-4000-8000-000000000001'),
  9,
  'equal timestamps keep the larger page'
);

select public.save_reading_progress(
  'd1000000-0000-4000-8000-000000000001', 1, 10, now() + interval '6 minutes'
);
select ok(
  (select last_opened_at <= now() and last_opened_at >= now() - interval '5 seconds'
   from public.reading_progress
   where user_id = auth.uid() and document_id = 'd1000000-0000-4000-8000-000000000001'),
  'timestamps over five minutes ahead are clamped to server now'
);

delete from public.documents
where id = 'd1000000-0000-4000-8000-000000000001';
select is(
  (select count(*) from public.documents where id = 'd1000000-0000-4000-8000-000000000001')::integer,
  1,
  'authenticated clients cannot hard-delete a document row'
);

reset role;
set local role service_role;
update public.documents
set deleted_at = now(), is_published = false
where id = 'd1000000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub', 'a1000000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claims', '{"sub":"a1000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
select is(
  (select count(*) from public.documents where id = 'd1000000-0000-4000-8000-000000000001')::integer,
  0,
  'tombstoned documents are no longer readable by the owner'
);
select is(
  (select count(*) from public.document_progress where owner_id = auth.uid() and document_id = 'd1000000-0000-4000-8000-000000000001')::integer,
  1,
  'tombstoning preserves favorite state'
);
select is(
  (select current_page from public.reading_progress where user_id = auth.uid() and document_id = 'd1000000-0000-4000-8000-000000000001'),
  1,
  'tombstoning preserves reading progress'
);

select * from finish();
rollback;
