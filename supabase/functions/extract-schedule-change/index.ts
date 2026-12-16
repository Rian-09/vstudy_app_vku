import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { buildExtractionPrompt, parseModelJson, validateChanges } from './extraction.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...corsHeaders, 'Content-Type': 'application/json' },
});

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json({ error: 'Chỉ hỗ trợ POST.' }, 405);

  const authorization = request.headers.get('Authorization');
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!authorization?.startsWith('Bearer ') || !supabaseUrl || !anonKey) {
    return json({ error: 'Phiên đăng nhập không hợp lệ hoặc dịch vụ chưa cấu hình.' }, 401);
  }
  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user || !user.email?.toLowerCase().endsWith('@vku.udn.vn')) {
    return json({ error: 'Chỉ tài khoản email VKU đã đăng nhập mới sử dụng được tính năng này.' }, 403);
  }

  const body = await request.json().catch(() => null) as Record<string, unknown> | null;
  const textFields = ['subject', 'sender', 'sent_at', 'content', 'today'] as const;
  if (!body || textFields.some((key) => typeof body[key] !== 'string')) {
    return json({ error: 'Thông tin email gửi lên không hợp lệ.' }, 400);
  }
  const input = {
    subject: (body.subject as string).slice(0, 500),
    sender: (body.sender as string).slice(0, 300),
    sentAt: (body.sent_at as string).slice(0, 50),
    content: (body.content as string).slice(0, 4000),
    today: (body.today as string).slice(0, 10),
    subjects: Array.isArray(body.subjects)
      ? body.subjects.filter((item): item is string => typeof item === 'string').slice(0, 100).map((item) => item.slice(0, 200))
      : [],
  };
  const apiKey = Deno.env.get('GEMINI_API_KEY');
  if (!apiKey) return json({ error: 'Dịch vụ AI chưa được cấu hình.' }, 503);
  const model = Deno.env.get('GEMINI_MODEL') ?? 'gemini-3.8-flash';
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 30_000);
  try {
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${apiKey}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: buildExtractionPrompt(input) }] }],
          generationConfig: { responseMimeType: 'application/json', temperature: 0.1 },
        }),
        signal: controller.signal,
      },
    );
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) return json({ error: 'AI chưa thể phân tích email lúc này.' }, 502);
    const generated = payload?.candidates?.[0]?.content?.parts?.map((part: { text?: unknown }) =>
      typeof part.text === 'string' ? part.text : '').join('');
    const parsed = typeof generated === 'string' ? parseModelJson(generated) : null;
    const changes = validateChanges(parsed);
    if (!changes) return json({ error: 'AI trả về dữ liệu lịch không đúng định dạng.' }, 502);
    return json({ changes });
  } catch {
    return json({ error: 'Không thể phân tích email lúc này. Vui lòng thử lại.' }, 504);
  } finally {
    clearTimeout(timeout);
  }
});
