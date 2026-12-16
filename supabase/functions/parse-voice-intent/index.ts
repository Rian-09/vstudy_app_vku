import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...corsHeaders, 'Content-Type': 'application/json' },
});
const validDate = (value: unknown): value is string => {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value;
};

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json({ error: 'Chỉ hỗ trợ POST.' }, 405);
  const authorization = request.headers.get('Authorization');
  const url = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!authorization?.startsWith('Bearer ') || !url || !anonKey) {
    return json({ error: 'Phiên đăng nhập không hợp lệ.' }, 401);
  }
  const supabase = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user || !user.email?.toLowerCase().endsWith('@vku.udn.vn')) {
    return json({ error: 'Chỉ tài khoản VKU đã đăng nhập mới sử dụng được tính năng này.' }, 403);
  }
  const body = await request.json().catch(() => null) as Record<string, unknown> | null;
  if (!body || typeof body.text !== 'string' || body.text.trim().length === 0 ||
      body.text.length > 500 || !validDate(body.today)) {
    return json({ error: 'Câu hỏi hoặc ngày hiện tại không hợp lệ.' }, 400);
  }
  const apiKey = Deno.env.get('GEMINI_API_KEY');
  if (!apiKey) return json({ error: 'Dịch vụ AI chưa được cấu hình.' }, 503);
  const model = Deno.env.get('GEMINI_MODEL') ?? 'gemini-3.8-flash';
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 15_000);
  try {
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${apiKey}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: `Phân loại câu hỏi tiếng Việt thành type: schedule, deadline hoặc both; xác định ngày hỏi theo ngày hiện tại ${body.today}. Chỉ trả JSON {"type":"schedule|deadline|both","date":"YYYY-MM-DD"}. Không trả lời câu hỏi và không suy đoán dữ liệu lịch. Nếu không xác định được type/date, trả JSON {"type":"unknown","date":""}. Câu hỏi: ${body.text}` }] }],
          generationConfig: { responseMimeType: 'application/json', temperature: 0 },
        }),
        signal: controller.signal,
      },
    );
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) return json({ error: 'Chưa phân tích được câu hỏi.' }, 502);
    const text = payload?.candidates?.[0]?.content?.parts?.map((part: { text?: unknown }) =>
      typeof part.text === 'string' ? part.text : '').join('');
    let parsed: Record<string, unknown>;
    try { parsed = JSON.parse(text); } catch { return json({ error: 'Kết quả phân tích không hợp lệ.' }, 502); }
    if (!['schedule', 'deadline', 'both', 'unknown'].includes(parsed.type as string)) {
      return json({ error: 'Loại câu hỏi không hợp lệ.' }, 502);
    }
    if (parsed.type === 'unknown') return json({ type: 'unknown', date: '' });
    if (!validDate(parsed.date)) return json({ error: 'Ngày phân tích không hợp lệ.' }, 502);
    return json({ type: parsed.type, date: parsed.date });
  } catch {
    return json({ error: 'Không thể phân tích câu hỏi lúc này.' }, 504);
  } finally {
    clearTimeout(timeout);
  }
});
