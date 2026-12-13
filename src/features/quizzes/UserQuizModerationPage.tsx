import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useState } from 'react';
import { toast } from 'sonner';
import { listPendingUserQuizzes, reviewUserQuiz } from './userQuizModerationService';

export function UserQuizModerationPage() {
  const [page, setPage] = useState(0);
  const queryClient = useQueryClient();
  const query = useQuery({
    queryKey: ['pending-user-quizzes', page],
    queryFn: () => listPendingUserQuizzes(page),
  });

  async function decide(id: string, approve: boolean) {
    const note = approve ? undefined : window.prompt('Ghi chú từ chối (không bắt buộc):') ?? undefined;
    try {
      await reviewUserQuiz(id, approve, note);
      toast.success(approve ? 'Đã duyệt đề ôn.' : 'Đã từ chối đề ôn.');
      await queryClient.invalidateQueries({ queryKey: ['pending-user-quizzes'] });
      await queryClient.invalidateQueries({ queryKey: ['quizzes'] });
    } catch (error) {
      toast.error(`Không thể xử lý đề: ${error instanceof Error ? error.message : String(error)}`);
    }
  }

  return (
    <section className="space-y-5">
      <header>
        <h1 className="text-2xl font-bold text-brand-ink">Duyệt đề ôn của người dùng</h1>
        <p className="mt-1 text-sm text-brand-muted">Đề chỉ được công khai sau khi quản trị viên duyệt.</p>
      </header>
      {query.isLoading && <p role="status">Đang tải danh sách...</p>}
      {query.isError && <div role="alert" className="rounded-xl bg-red-50 p-4 text-red-700">Không tải được danh sách: {query.error.message}</div>}
      {query.isSuccess && query.data.length === 0 && <p className="rounded-xl bg-white p-6">Không có đề đang chờ duyệt.</p>}
      {query.data?.map((quiz) => (
        <article key={quiz.id} className="rounded-2xl bg-white p-5 shadow-panel">
          <div className="flex flex-wrap items-start justify-between gap-3">
            <div>
              <h2 className="font-semibold text-brand-ink">{quiz.title}</h2>
              <p className="text-sm text-brand-muted">Môn: {quiz.subjects?.name ?? 'Chưa phân loại'} · Người tạo: {quiz.created_by ?? 'Không rõ'}</p>
              <p className="text-xs text-brand-muted">Gửi lúc: {quiz.submitted_at ? new Date(quiz.submitted_at).toLocaleString() : '—'}</p>
            </div>
            <div className="flex gap-2">
              <button className="rounded-lg bg-emerald-700 px-3 py-2 text-sm font-semibold text-white" onClick={() => void decide(quiz.id, true)}>Duyệt</button>
              <button className="rounded-lg bg-red-700 px-3 py-2 text-sm font-semibold text-white" onClick={() => void decide(quiz.id, false)}>Từ chối</button>
            </div>
          </div>
          <ol className="mt-4 list-decimal space-y-2 pl-5 text-sm">
            {quiz.quiz_questions.map((question) => <li key={question.id}>{question.question_text}<ul className="list-disc pl-5 text-brand-muted">{[...question.quiz_options].sort((a, b) => a.option_index - b.option_index).map((option) => <li key={option.option_index} className={option.is_correct ? 'font-semibold text-emerald-700' : ''}>{option.option_text}{option.is_correct ? ' · Đáp án' : ''}</li>)}</ul></li>)}
          </ol>
        </article>
      ))}
      <footer className="flex items-center justify-center gap-3">
        <button className="rounded-lg border px-3 py-2" disabled={page === 0} onClick={() => setPage((value) => value - 1)}>Trước</button>
        <span>Trang {page + 1}</span>
        <button className="rounded-lg border px-3 py-2" disabled={(query.data?.length ?? 0) < 20} onClick={() => setPage((value) => value + 1)}>Tiếp</button>
      </footer>
    </section>
  );
}
