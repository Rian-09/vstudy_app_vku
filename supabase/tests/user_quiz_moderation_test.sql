begin;
select plan(21);

insert into auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
values
 ('a5000000-0000-4000-8000-000000000001','authenticated','authenticated','quiz-a@example.test','',now(),'{}','{}',now(),now()),
 ('b5000000-0000-4000-8000-000000000002','authenticated','authenticated','quiz-b@example.test','',now(),'{}','{}',now(),now()),
 ('c5000000-0000-4000-8000-000000000003','authenticated','authenticated','quiz-admin@example.test','',now(),'{}','{}',now(),now());
insert into public.profiles(id,email,role) values
 ('a5000000-0000-4000-8000-000000000001','quiz-a@example.test','STUDENT'),
 ('b5000000-0000-4000-8000-000000000002','quiz-b@example.test','STUDENT'),
 ('c5000000-0000-4000-8000-000000000003','quiz-admin@example.test','ADMIN')
on conflict (id) do update set role=excluded.role;
insert into public.subjects(id,code,name,is_active)
values ('d5000000-0000-4000-8000-000000000004','TST500','Quiz test',true);
insert into public.documents(id,subject_id,title,category,file_path,file_type,is_published,created_by)
values ('e5000000-0000-4000-8000-000000000005','d5000000-0000-4000-8000-000000000004','Favorite source','course','test/favorite.pdf','pdf',true,'a5000000-0000-4000-8000-000000000001');

set local role authenticated;
select set_config('request.jwt.claim.sub','a5000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"a5000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select ok(public.user_save_quiz(null,'d5000000-0000-4000-8000-000000000004','Private quiz','',30,'practice',
  'uploaded',null,
  '[{"questionText":"Question?","options":["A","B","C","D"],"correctIndex":1,"explanation":"Because."}]'::jsonb) is not null,
  'active learner can save a validated private quiz');
select is((select source_type from public.quizzes where title='Private quiz'),'uploaded','uploaded source type is retained');
select is((select source_document_id::text from public.quizzes where title='Private quiz'),null,'uploaded quiz has no system document id');
insert into public.document_progress(owner_id,document_id,is_saved)
values (auth.uid(),'e5000000-0000-4000-8000-000000000005',true);
select public.user_save_quiz(null,'d5000000-0000-4000-8000-000000000004','Favorite quiz','',30,'practice','favorite_document',
  'e5000000-0000-4000-8000-000000000005',
  '[{"questionText":"Source question?","options":["A","B","C","D"],"correctIndex":0}]'::jsonb);
select is((select source_type from public.quizzes where title='Favorite quiz'),'favorite_document','favorite document source is retained');
select is((select source_document_id::text from public.quizzes where title='Favorite quiz'),
  'e5000000-0000-4000-8000-000000000005','favorite quiz retains source document id');
select is((select count(*)::integer from public.quizzes where title='Private quiz'),1,'creator can read own private quiz');
select user_submit_quiz((select id from public.quizzes where title='Private quiz'));
select is((select review_status from public.quizzes where title='Private quiz'),'pending','submission becomes pending');
select is((select is_published from public.quizzes where title='Private quiz'),false,'pending quiz stays unpublished');

select set_config('request.jwt.claim.sub','b5000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"b5000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
select is((select count(*)::integer from public.quizzes where title='Private quiz'),0,'other learner cannot read pending quiz');
select throws_ok(
  $$select public.admin_review_user_quiz((select id from public.quizzes where title='Private quiz'),true,null)$$,
  'P0001', 'Administrator access required', 'non-admin cannot approve quiz');

select set_config('request.jwt.claim.sub','a5000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"a5000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select throws_ok(
  $$select public.user_save_quiz((select id from public.quizzes where title='Private quiz'),'d5000000-0000-4000-8000-000000000004','Changed','',30,'practice','uploaded',null,'[{"questionText":"Q","options":["A","B","C","D"],"correctIndex":0}]'::jsonb)$$,
  'P0001', 'Quiz is unavailable or cannot be edited', 'creator cannot edit pending quiz');
select throws_ok(
  $$select public.user_delete_quiz((select id from public.quizzes where title='Private quiz'))$$,
  'P0001', 'Quiz cannot be deleted', 'creator cannot delete pending quiz');
select user_withdraw_quiz((select id from public.quizzes where title='Private quiz'));
select is((select review_status from public.quizzes where title='Private quiz'),'private','withdrawal returns quiz to private');
select user_submit_quiz((select id from public.quizzes where title='Private quiz'));

select set_config('request.jwt.claim.sub','c5000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"c5000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
select admin_review_user_quiz((select id from public.quizzes where title='Private quiz'),false,'Please revise');
select is((select review_status from public.quizzes where title='Private quiz'),'rejected','admin rejection sets private review state');
select is((select is_published from public.quizzes where title='Private quiz'),false,'rejected quiz stays unpublished');
select set_config('request.jwt.claim.sub','a5000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"a5000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select is((select rejection_note from public.quizzes where title='Private quiz'),'Please revise','creator can read rejection note');
select user_save_quiz((select id from public.quizzes where title='Private quiz'),'d5000000-0000-4000-8000-000000000004','Revised quiz','',30,'practice','uploaded',null,
  '[{"questionText":"Revised?","options":["A","B","C","D"],"correctIndex":0}]'::jsonb);
select is((select review_status from public.quizzes where title='Revised quiz'),'private','rejected quiz can be revised privately');
select user_submit_quiz((select id from public.quizzes where title='Revised quiz'));
select set_config('request.jwt.claim.sub','c5000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"c5000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
select admin_review_user_quiz((select id from public.quizzes where title='Revised quiz'),true,null);
select is((select is_published from public.quizzes where title='Revised quiz'),true,'admin approval publishes atomically');
select is((select count(*)::integer from public.admin_audit_logs where action='quiz.approved'),1,'approval is recorded in admin audit log');
select set_config('request.jwt.claim.sub','b5000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"b5000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
insert into public.quiz_attempts(owner_id,quiz_id,completed_at,score,correct_count)
select auth.uid(),id,now(),100,1 from public.quizzes where title='Revised quiz';
select is((select owner_id::text from public.quiz_attempts qa join public.quizzes q on q.id=qa.quiz_id where q.title='Revised quiz'),
  'b5000000-0000-4000-8000-000000000002','attempt remains owned by learner who took the quiz');
select is((select count(*)::integer from public.quizzes where title='Revised quiz'),1,'approved quiz appears in public catalog');
select * from finish();
rollback;
