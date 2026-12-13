begin;

select plan(10);

insert into auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  ('a2000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'ai-a@example.test', '', now(), '{}', '{}', now(), now()),
  ('b2000000-0000-4000-8000-000000000002', 'authenticated', 'authenticated', 'ai-b@example.test', '', now(), '{}', '{}', now(), now());

insert into public.ai_chats (id, user_id, title)
values
  ('c2000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000001', 'A chat'),
  ('c2000000-0000-4000-8000-000000000002', 'b2000000-0000-4000-8000-000000000002', 'B chat');

insert into public.ai_messages (user_id, chat_id, role, content)
values
  ('a2000000-0000-4000-8000-000000000001', 'c2000000-0000-4000-8000-000000000001', 'user', 'A message'),
  ('b2000000-0000-4000-8000-000000000002', 'c2000000-0000-4000-8000-000000000002', 'user', 'B message');

insert into public.ai_summaries (user_id, source_type, source_name, content)
values
  ('a2000000-0000-4000-8000-000000000001', 'saved', 'A source', 'A summary'),
  ('b2000000-0000-4000-8000-000000000002', 'saved', 'B source', 'B summary');

insert into public.study_roadmaps (user_id, goal, content, based_on_stats)
values
  ('a2000000-0000-4000-8000-000000000001', 'A goal', '{"weeks":[]}', '{}'),
  ('b2000000-0000-4000-8000-000000000002', 'B goal', '{"weeks":[]}', '{}');

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a2000000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claims', '{"sub":"a2000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

select is((select count(*) from public.ai_chats)::integer, 1, 'A reads only A chats');
select is((select count(*) from public.ai_messages)::integer, 1, 'A reads only A messages');
select is((select count(*) from public.ai_summaries)::integer, 1, 'A reads only A summaries');
select is((select count(*) from public.study_roadmaps)::integer, 1, 'A reads only A roadmaps');

insert into public.ai_chats (user_id, title)
values (auth.uid(), 'A new chat');
select is((select count(*) from public.ai_chats)::integer, 2, 'A can create an owned chat');

insert into public.ai_messages (user_id, chat_id, role, content)
values (auth.uid(), 'c2000000-0000-4000-8000-000000000001', 'assistant', 'A answer');
select is((select count(*) from public.ai_messages)::integer, 2, 'A can create a message in an owned chat');

insert into public.ai_summaries (user_id, source_type, source_name, content)
values (auth.uid(), 'uploaded', 'A upload', 'A uploaded summary');
select is((select count(*) from public.ai_summaries)::integer, 2, 'A can create an owned summary');

insert into public.study_roadmaps (user_id, goal, content, based_on_stats)
values (auth.uid(), 'A new goal', '{"weeks":[]}', '{}');
select is((select count(*) from public.study_roadmaps)::integer, 2, 'A can create an owned roadmap');

update public.ai_chats set title = 'Changed by A'
where user_id = 'b2000000-0000-4000-8000-000000000002';
select is(
  (select title from public.ai_chats where id = 'c2000000-0000-4000-8000-000000000002'),
  'B chat',
  'A cannot update B chat'
);

update public.study_roadmaps set goal = 'Changed by A'
where user_id = 'b2000000-0000-4000-8000-000000000002';
select is(
  (select goal from public.study_roadmaps where user_id = 'b2000000-0000-4000-8000-000000000002'),
  'B goal',
  'A cannot update B roadmap'
);

select * from finish();
rollback;
