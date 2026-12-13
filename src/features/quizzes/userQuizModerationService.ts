import { requireSupabase } from '../../lib/supabase/client';

export type PendingUserQuiz = {
  id: string;
  title: string;
  description: string;
  created_by: string | null;
  submitted_at: string | null;
  subjects: { name: string } | null;
  quiz_questions: Array<{
    id: string;
    question_text: string;
    quiz_options: Array<{ option_text: string; option_index: number; is_correct: boolean }>;
  }>;
};

export async function listPendingUserQuizzes(page: number, pageSize = 20) {
  const { data, error } = await requireSupabase()
    .from('quizzes')
    .select('id,title,description,created_by,submitted_at,subjects(name),quiz_questions(id,question_text,quiz_options(option_text,option_index,is_correct))')
    .eq('review_status', 'pending')
    .eq('is_published', false)
    .order('submitted_at', { ascending: true })
    .range(page * pageSize, (page + 1) * pageSize - 1);
  if (error) throw error;
  return (data ?? []) as unknown as PendingUserQuiz[];
}

export async function reviewUserQuiz(id: string, approve: boolean, note?: string) {
  const { error } = await requireSupabase().rpc('admin_review_user_quiz', {
    p_quiz_id: id,
    p_approve: approve,
    p_note: note?.trim() || null,
  });
  if (error) throw error;
}
