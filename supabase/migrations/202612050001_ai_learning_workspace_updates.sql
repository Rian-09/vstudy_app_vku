alter table public.ai_chats
  add column if not exists updated_at timestamptz not null default now();

alter table public.ai_messages
  add column if not exists source_document_id uuid
    references public.documents(id) on delete set null;

update public.ai_chats
set updated_at = created_at
where updated_at is null;

create index if not exists ai_chats_user_updated_idx
  on public.ai_chats(user_id, updated_at desc);
