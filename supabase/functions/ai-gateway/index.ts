import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { strFromU8, unzipSync } from 'https://esm.sh/fflate@0.8.2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...corsHeaders, 'Content-Type': 'application/json' },
});

const MAX_UPLOAD_BYTES = 15 * 1024 * 1024;
const MAX_TEXT_CHARS = 100_000;
const MODEL_FALLBACK = 'gemini-3.8-flash';
const TEXT_FILE_EXTENSIONS = new Set([
  'txt', 'md', 'markdown', 'csv', 'tsv', 'json', 'html', 'htm', 'xml',
  'yaml', 'yml', 'log', 'sql', 'java', 'dart', 'py', 'js', 'ts', 'css',
  'c', 'cpp', 'h', 'cs',
]);

type UploadedFile = { name?: unknown; content_type?: unknown; base64?: unknown; extracted_text?: unknown };
type GatewayBody = {
  action?: unknown;
  document_id?: unknown;
  uploaded_file?: UploadedFile;
  chat_id?: unknown;
  question?: unknown;
  goal?: unknown;
  duration_minutes?: unknown;
  exam_date?: unknown;
  exam_time?: unknown;
  timezone_offset_minutes?: unknown;
};

function decodeBase64(value: string): Uint8Array | null {
  try {
    const binary = atob(value.replace(/^data:[^,]+,/, ''));
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    return bytes;
  } catch {
    return null;
  }
}

function documentExtension(fileType: string, filePath: string) {
  const normalizedType = fileType.toLowerCase().replace(/^\./, '');
  const knownExtensions = new Set([
    ...TEXT_FILE_EXTENSIONS, 'pdf', 'png', 'jpg', 'jpeg', 'webp', 'gif',
    'docx', 'pptx',
  ]);
  if (knownExtensions.has(normalizedType)) return normalizedType;
  const mimeExtensions: Record<string, string> = {
    'application/pdf': 'pdf',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation': 'pptx',
    'image/png': 'png',
    'image/jpeg': 'jpeg',
    'image/webp': 'webp',
    'image/gif': 'gif',
  };
  if (mimeExtensions[normalizedType]) return mimeExtensions[normalizedType];
  return filePath.split('?')[0].match(/\.([^.\/]+)$/)?.[1].toLowerCase() ?? '';
}

function decodeXml(value: string) {
  return value.replace(
    /&(#x[0-9a-f]+|#\d+|amp|lt|gt|quot|apos);/gi,
    (entity, value: string) => {
      if (value[0] === '#') {
        const code = value[1]?.toLowerCase() === 'x'
          ? Number.parseInt(value.slice(2), 16)
          : Number.parseInt(value.slice(1), 10);
        return Number.isFinite(code) && code <= 0x10ffff
          ? String.fromCodePoint(code)
          : entity;
      }
      const entities: Record<string, string> = {
        amp: '&',
        lt: '<',
        gt: '>',
        quot: '"',
        apos: "'",
      };
      return entities[value.toLowerCase()] ?? entity;
    },
  );
}

function extractOfficeText(bytes: Uint8Array, extension: 'docx' | 'pptx') {
  let archive: Record<string, Uint8Array>;
  try {
    archive = unzipSync(bytes);
  } catch {
    throw Object.assign(new Error('Tệp Office bị lỗi hoặc không đọc được.'), {
      code: 'invalid_document',
      status: 422,
    });
  }

  const paths = Object.keys(archive)
    .filter((path) => extension === 'docx'
      ? path === 'word/document.xml'
      : /^ppt\/slides\/slide\d+\.xml$/.test(path))
    .sort((left, right) => left.localeCompare(right, undefined, { numeric: true }));
  const tagPattern = extension === 'docx'
    ? /<w:t\b[^>]*>([\s\S]*?)<\/w:t>/g
    : /<a:t\b[^>]*>([\s\S]*?)<\/a:t>/g;
  const text = paths
    .map((path) => [...strFromU8(archive[path]).matchAll(tagPattern)]
      .map((match) => decodeXml(match[1].replace(/<[^>]+>/g, '')).trim())
      .filter(Boolean)
      .join(' '))
    .filter(Boolean)
    .join('\n')
    .trim();
  if (!text) {
    throw Object.assign(new Error('Tài liệu Office không có văn bản để tóm tắt.'), {
      code: 'empty_document',
      status: 422,
    });
  }
  return text;
}

function errorMessage(value: unknown): string {
  if (value && typeof value === 'object' && 'message' in value) {
    return String((value as { message: unknown }).message);
  }
  return String(value ?? 'Unknown error');
}

function safeJson(text: string): unknown | null {
  const cleaned = text.trim().replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '');
  try { return JSON.parse(cleaned); } catch { /* Try extracting a JSON object from surrounding prose. */ }
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try { return JSON.parse(cleaned.slice(start, end + 1)); } catch { return null; }
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json({ code: 'method_not_allowed', error: 'Chỉ hỗ trợ POST.' }, 405);

  const authorization = request.headers.get('Authorization');
  if (!authorization?.startsWith('Bearer ')) {
    return json({ code: 'unauthorized', error: 'Vui lòng đăng nhập để sử dụng AI.' }, 401);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!supabaseUrl || !anonKey) {
    return json({ code: 'server_not_configured', error: 'Dịch vụ chưa được cấu hình.' }, 503);
  }

  // Mọi truy vấn dùng JWT người dùng để RLS giới hạn dữ liệu.
  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) return json({ code: 'unauthorized', error: 'Phiên đăng nhập không hợp lệ.' }, 401);

  const body = await request.json().catch(() => null) as GatewayBody | null;
  if (!body || typeof body !== 'object') {
    return json({ code: 'invalid_request', error: 'Dữ liệu gửi lên không hợp lệ.' }, 400);
  }

  const apiKey = Deno.env.get('GEMINI_API_KEY');
  if (!apiKey) return json({ code: 'ai_not_configured', error: 'Dịch vụ AI chưa được cấu hình.' }, 503);
  const model = Deno.env.get('GEMINI_MODEL') ?? MODEL_FALLBACK;
  const action = typeof body.action === 'string' ? body.action : '';
  const startedAt = new Date();

  const recordSession = async (activityType: 'summary' | 'qa', documentId: string | null, subject: string | null) => {
    const endedAt = new Date();
    const rawDuration = Number(body.duration_minutes);
    const duration = Number.isFinite(rawDuration) ? Math.min(1440, Math.max(0, Math.floor(rawDuration))) : 1;
    const { error } = await supabase.from('study_sessions').insert({
      user_id: user.id,
      document_id: documentId,
      subject,
      started_at: startedAt.toISOString(),
      ended_at: endedAt.toISOString(),
      duration_minutes: duration,
      activity_type: activityType,
    });
    if (error) console.error('study session insert failed:', error.message);
  };

  const generate = async (prompt: string, inlineData?: { mimeType: string; data: string }) => {
    const parts: Array<Record<string, unknown>> = [{ text: prompt }];
    if (inlineData) parts.push({ inline_data: { mime_type: inlineData.mimeType, data: inlineData.data } });
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 55_000);
    try {
      const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${apiKey}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ contents: [{ role: 'user', parts }] }),
          signal: controller.signal,
        },
      );
      const payload = await response.json().catch(() => ({}));
      if (!response.ok) {
        const message = errorMessage(payload?.error);
        if (response.status === 429 || /quota|rate.?limit/i.test(message)) {
          throw Object.assign(new Error('AI đang quá tải hoặc đã hết quota. Vui lòng thử lại sau.'), { code: 'quota_exceeded', status: 429 });
        }
        console.error('Gemini request failed:', response.status, message);
        throw Object.assign(new Error('AI chưa thể xử lý yêu cầu. Vui lòng thử lại sau.'), { code: 'gemini_error', status: 502 });
      }
      const answer = payload?.candidates?.[0]?.content?.parts
        ?.map((part: { text?: unknown }) => typeof part.text === 'string' ? part.text : '')
        .join('').trim();
      if (!answer) throw Object.assign(new Error('AI không trả về nội dung.'), { code: 'empty_ai_response', status: 502 });
      return answer as string;
    } catch (error) {
      if (error instanceof DOMException && error.name === 'AbortError') {
        throw Object.assign(new Error('AI phản hồi quá thời gian. Vui lòng thử lại.'), { code: 'ai_timeout', status: 504 });
      }
      throw error;
    } finally {
      clearTimeout(timeout);
    }
  };

  const generateStream = async (
    prompt: string,
    onToken: (token: string) => void,
    signal: AbortSignal,
  ) => {
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:streamGenerateContent?alt=sse&key=${apiKey}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: prompt }] }],
          generationConfig: { maxOutputTokens: 2048 },
        }),
        signal,
      },
    );
    if (!response.ok) {
      const payload = await response.json().catch(() => ({}));
      const providerMessage = errorMessage(payload?.error);
      console.error('Gemini streaming request failed:', response.status, providerMessage);
      throw Object.assign(
        new Error(response.status === 429
          ? 'AI đang quá tải hoặc đã hết quota. Vui lòng thử lại sau.'
          : 'AI chưa thể xử lý yêu cầu. Vui lòng thử lại sau.'),
        {
          code: response.status === 429 ? 'quota_exceeded' : 'gemini_error',
          status: response.status === 429 ? 429 : 502,
        },
      );
    }
    if (!response.body) {
      throw Object.assign(new Error('AI không mở được luồng trả lời.'), {
        code: 'empty_ai_stream',
        status: 502,
      });
    }

    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let buffer = '';
    let answer = '';
    const consumeLine = (line: string) => {
      const trimmed = line.trim();
      if (!trimmed.startsWith('data:')) return;
      const data = trimmed.slice(5).trim();
      if (!data || data === '[DONE]') return;
      let payload: {
        candidates?: Array<{
          content?: { parts?: Array<{ text?: unknown }> };
        }>;
      };
      try {
        payload = JSON.parse(data);
      } catch {
        throw Object.assign(new Error('Luồng trả lời từ AI không hợp lệ.'), {
          code: 'invalid_ai_stream',
          status: 502,
        });
      }
      const token = payload.candidates?.[0]?.content?.parts
        ?.map((part) => typeof part.text === 'string' ? part.text : '')
        .join('') ?? '';
      if (token) {
        answer += token;
        onToken(token);
      }
    };

    while (true) {
      const { value, done } = await reader.read();
      buffer += decoder.decode(value, { stream: !done });
      const lines = buffer.split(/\r?\n/);
      buffer = lines.pop() ?? '';
      for (const line of lines) consumeLine(line);
      if (done) break;
    }
    if (buffer) consumeLine(buffer);
    if (!answer.trim()) {
      throw Object.assign(new Error('AI không trả về nội dung.'), {
        code: 'empty_ai_response',
        status: 502,
      });
    }
    return answer.trim();
  };

  const loadDocument = async (documentId: string) => {
    const { data, error } = await supabase.from('documents')
      .select('id,user_id,title,subject,file_path,file_type,file_size,extracted_text,is_published')
      .eq('id', documentId).maybeSingle();
    if (error || !data || (data.user_id !== user.id && data.is_published !== true)) {
      throw Object.assign(new Error('Không tìm thấy tài liệu hoặc bạn không có quyền truy cập.'), { code: 'document_not_found', status: 404 });
    }
    return data;
  };

  const documentContent = async (document: Record<string, unknown>) => {
    const extracted = typeof document.extracted_text === 'string' ? document.extracted_text.trim() : '';
    if (extracted) return { text: extracted.slice(0, MAX_TEXT_CHARS), inlineData: undefined as { mimeType: string; data: string } | undefined };
    const filePath = typeof document.file_path === 'string' ? document.file_path : '';
    if (!filePath) throw Object.assign(new Error('Tài liệu chưa có nội dung để AI đọc.'), { code: 'file_not_readable', status: 422 });
    const { data: file, error } = await supabase.storage.from('documents').download(filePath);
    if (error || !file) throw Object.assign(new Error('Không tải được tệp tài liệu.'), { code: 'file_not_readable', status: 422 });
    if (file.size > MAX_UPLOAD_BYTES) throw Object.assign(new Error('Tệp vượt quá giới hạn 15 MB.'), { code: 'file_too_large', status: 413 });
    const bytes = new Uint8Array(await file.arrayBuffer());
    const storedFileType = typeof document.file_type === 'string'
      ? document.file_type
      : '';
    const extension = documentExtension(storedFileType, filePath) ||
      documentExtension(file.type, filePath);
    if (extension === 'docx' || extension === 'pptx') {
      return {
        text: extractOfficeText(bytes, extension).slice(0, MAX_TEXT_CHARS),
        inlineData: undefined,
      };
    }
    if (TEXT_FILE_EXTENSIONS.has(extension) || file.type.startsWith('text/')) {
      let text = new TextDecoder('utf-8', { fatal: false }).decode(bytes).trim();
      if (extension === 'html' || extension === 'htm' || extension === 'xml') {
        text = decodeXml(
          text.replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1>/gi, ' ')
            .replace(/<[^>]+>/g, ' ')
            .replace(/\s+/g, ' '),
        ).trim();
      }
      if (!text) {
        throw Object.assign(new Error('Tài liệu không có văn bản để tóm tắt.'), { code: 'empty_document', status: 422 });
      }
      return { text: text.slice(0, MAX_TEXT_CHARS), inlineData: undefined };
    }
    const mimeType = extension === 'pdf'
      ? 'application/pdf'
      : ({
        png: 'image/png',
        jpg: 'image/jpeg',
        jpeg: 'image/jpeg',
        webp: 'image/webp',
        gif: 'image/gif',
      } as Record<string, string>)[extension];
    if (!mimeType) {
      throw Object.assign(
        new Error('Định dạng chưa hỗ trợ. Hãy dùng PDF, DOCX, PPTX, ảnh hoặc tệp văn bản; tệp DOC/PPT cũ cần chuyển sang DOCX/PPTX.'),
        { code: 'unsupported_file', status: 422 },
      );
    }
    let binary = '';
    for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    return { text: '', inlineData: { mimeType, data: btoa(binary) } };
  };

  const loadFavoriteDocument = async (documentId: string) => {
    const { data: favorite, error } = await supabase.from('document_progress')
      .select('is_saved').eq('owner_id', user.id).eq('document_id', documentId).maybeSingle();
    if (error || favorite?.is_saved !== true) {
      throw Object.assign(new Error('Hãy chọn tài liệu đang có trong mục yêu thích.'), { code: 'document_not_favorite', status: 403 });
    }
    return loadDocument(documentId);
  };

  try {
    if (action === 'scan_timetable') {
      const uploaded = body.uploaded_file;
      const mimeType = typeof uploaded?.content_type === 'string' ? uploaded.content_type : '';
      const encoded = typeof uploaded?.base64 === 'string' ? uploaded.base64 : '';
      if (!/^image\/(png|jpeg|webp)$/.test(mimeType) || !encoded) {
        return json({ code: 'invalid_timetable_image', error: 'Cần ảnh PNG, JPG hoặc WEBP để quét.' }, 400);
      }
      const bytes = decodeBase64(encoded);
      if (!bytes) return json({ code: 'invalid_timetable_image', error: 'Dữ liệu ảnh không hợp lệ.' }, 422);
      if (bytes.byteLength > MAX_UPLOAD_BYTES) {
        return json({ code: 'file_too_large', error: 'Ảnh vượt quá giới hạn 15 MB.' }, 413);
      }
      let binary = '';
      for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
      const generated = safeJson(await generate(
        `Bạn trích xuất thời khóa biểu tuần theo đúng các cột ngày trong ảnh. Chỉ đưa lớp nhìn thấy rõ, không suy đoán ô mờ/trống; gộp tiết liên tiếp của cùng lớp. Trả day_label là CHỮ ĐÚNG NHƯ NHÃN ĐẦU CỘT, tuyệt đối không tự đổi sang số weekday: HAI hoặc "Thứ 2" = thứ hai (weekday 1); BA hoặc "Thứ 3" = thứ ba (weekday 2); TƯ hoặc "Thứ 4" = thứ tư (weekday 3); NĂM hoặc "Thứ 5" = thứ năm (weekday 4); SÁU hoặc "Thứ 6" = thứ sáu (weekday 5); BẢY hoặc "Thứ 7" = thứ bảy (weekday 6); CN/CHỦ NHẬT = chủ nhật (weekday 7). Lưu ý quan trọng: số trong chữ "Thứ 2" là tên ngày thứ hai, KHÔNG phải weekday 2. Ví dụ bảng VKU ghi HAI, BA, TƯ, NĂM, SÁU, BẢY, CN thì lần lượt ánh xạ weekday 1,2,3,4,5,6,7. Tiết học là số nguyên 1-10. Chỉ trả JSON đúng schema {"entries":[{"day_label":"HAI","periods":[1,2],"subject":"Tên môn","location":"Phòng hoặc chuỗi rỗng","note":"Ghi chú hoặc chuỗi rỗng"}],"diagnostics":[]}. Không bao gồm lịch thi/deadline ngoài lịch học tuần.`,
        { mimeType, data: btoa(binary) },
      )) as { entries?: unknown; diagnostics?: unknown } | null;
      if (!generated || !Array.isArray(generated.entries)) {
        throw Object.assign(new Error('AI không nhận diện được cấu trúc thời khóa biểu.'), { code: 'invalid_timetable_result', status: 422 });
      }
      const weekdayForLabel = (label: unknown): number | null => {
        if (typeof label !== 'string') return null;
        const normalized = label.normalize('NFD').replace(/[\u0300-\u036f]/g, '')
          .replace(/đ/g, 'd').replace(/Đ/g, 'D').toUpperCase().replace(/[^A-Z0-9]/g, '');
        const labels: Record<string, number> = {
          HAI: 1, THU2: 1, T2: 1, MON: 1, MONDAY: 1,
          BA: 2, THU3: 2, T3: 2, TUE: 2, TUESDAY: 2,
          TU: 3, THU4: 3, T4: 3, WED: 3, WEDNESDAY: 3,
          NAM: 4, THU5: 4, T5: 4, THU: 4, THURSDAY: 4,
          SAU: 5, THU6: 5, T6: 5, FRI: 5, FRIDAY: 5,
          BAY: 6, THU7: 6, T7: 6, SAT: 6, SATURDAY: 6,
          CN: 7, CHUNHAT: 7, SUNDAY: 7, SUN: 7,
        };
        return labels[normalized] ?? null;
      };
      const entries = generated.entries.filter((entry: unknown) => {
        if (!entry || typeof entry !== 'object') return false;
        const value = entry as { day_label?: unknown; periods?: unknown; subject?: unknown };
        return weekdayForLabel(value.day_label) !== null
          && Array.isArray(value.periods) && value.periods.some((period) => Number.isInteger(period) && period >= 1 && period <= 10)
          && typeof value.subject === 'string' && value.subject.trim().length >= 2;
      }).map((raw) => {
        const entry = raw as Record<string, unknown>;
        return {
          weekday: weekdayForLabel(entry.day_label)!,
          periods: [...new Set((entry.periods as unknown[]).filter((period): period is number => Number.isInteger(period) && period >= 1 && period <= 10))].sort((a, b) => a - b),
          subject: String(entry.subject).trim().slice(0, 200),
          location: typeof entry.location === 'string' ? entry.location.trim().slice(0, 100) : '',
          note: typeof entry.note === 'string' ? entry.note.trim().slice(0, 500) : '',
        };
      });
      return json({
        entries,
        diagnostics: Array.isArray(generated.diagnostics) ? generated.diagnostics.filter((item): item is string => typeof item === 'string').slice(0, 10) : [],
        model,
      });
    }

    if (action === 'summarize') {
      const documentId = typeof body.document_id === 'string' ? body.document_id : null;
      let sourceName = '';
      let document: Record<string, unknown> | null = null;
      let text = '';
      let inlineData: { mimeType: string; data: string } | undefined;
      let sourceType: 'saved' | 'uploaded' = 'uploaded';
      if (documentId) {
        // Summarization is available for any document the signed-in user may read;
        // favorite state is only a library filter, not an authorization requirement.
        document = await loadDocument(documentId) as unknown as Record<string, unknown>;
        sourceName = String(document.title ?? 'Tài liệu');
        sourceType = 'saved';
        ({ text, inlineData } = await documentContent(document));
      } else {
        const uploaded = body.uploaded_file;
        const name = typeof uploaded?.name === 'string' ? uploaded.name.slice(0, 255) : '';
        const mimeType = typeof uploaded?.content_type === 'string' ? uploaded.content_type : '';
        const encoded = typeof uploaded?.base64 === 'string' ? uploaded.base64 : '';
        const extractedText = typeof uploaded?.extracted_text === 'string' ? uploaded.extracted_text.trim() : '';
        if (!name || (!encoded && !extractedText)) return json({ code: 'invalid_upload', error: 'Thiếu tệp hoặc nội dung tệp cần tóm tắt.' }, 400);
        sourceName = name;
        if (extractedText) {
          text = extractedText.slice(0, MAX_TEXT_CHARS);
        } else {
          const bytes = decodeBase64(encoded);
          if (!bytes) return json({ code: 'file_not_readable', error: 'Dữ liệu tệp không hợp lệ.' }, 422);
          if (bytes.byteLength > MAX_UPLOAD_BYTES) return json({ code: 'file_too_large', error: 'Tệp vượt quá giới hạn 15 MB.' }, 413);
          if (mimeType !== 'application/pdf' && !/^image\/(png|jpeg|webp|gif)$/.test(mimeType)) return json({ code: 'file_not_readable', error: 'Định dạng này cần gửi kèm extracted_text hoặc chuyển sang PDF/ảnh được hỗ trợ.' }, 422);
          let binary = '';
          for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
          inlineData = { mimeType, data: btoa(binary) };
        }
      }
      const sourcePrompt = text
        ? `Nội dung tài liệu:\n${text}`
        : `Hãy đọc tệp đính kèm có tên ${sourceName}.`;
      const validNode = (node: unknown): boolean => {
        if (!node || typeof node !== 'object') return false;
        const value = node as { label?: unknown; children?: unknown };
        return typeof value.label === 'string' && value.label.trim().length > 0
          && Array.isArray(value.children) && value.children.every(validNode);
      };
      const validRoot = (node: unknown): boolean => validNode(node);
      // Produce all summary views in one model request to reduce mobile latency
      // and avoid multiple sequential calls timing out at the edge-function boundary.
      const generated = safeJson(await generate(
        `Bạn là trợ lý học tập V-Study. Dựa duy nhất vào tài liệu, tạo đủ ba phần bằng tiếng Việt: tóm tắt ngắn gọn (brief), tóm tắt chi tiết có khái niệm/công thức và điều cần nhớ (detailed), sơ đồ tư duy (mind_map). Không tự bịa. Chỉ trả về JSON hợp lệ, không markdown, theo schema {"brief":"...","detailed":"...","mind_map":{"label":"chủ đề gốc","children":[{"label":"nhánh","children":[]}]}}. Sơ đồ phải có ít nhất một nhánh; mọi node phải có label không rỗng và children là mảng.\n\n${sourcePrompt}`,
        inlineData,
      )) as { brief?: unknown; detailed?: unknown; mind_map?: unknown } | null;
      const brief = typeof generated?.brief === 'string' ? generated.brief : '';
      const detailed = typeof generated?.detailed === 'string' ? generated.detailed : '';
      const mindMap = generated?.mind_map;
      if (!brief.trim() || !detailed.trim() || !validRoot(mindMap)) {
        throw Object.assign(new Error('AI không tạo được đầy đủ các chế độ tóm tắt.'), { code: 'invalid_summary_modes', status: 502 });
      }
      const content = JSON.stringify({ brief, detailed, mind_map: mindMap });
      const { data: summary, error } = await supabase.from('ai_summaries').insert({
        user_id: user.id,
        document_id: documentId,
        source_type: sourceType,
        source_name: sourceName,
        content,
      }).select('id,document_id,source_type,source_name,content,created_at').single();
      if (error) throw Object.assign(new Error('Không lưu được lịch sử tóm tắt.'), { code: 'summary_save_failed', status: 500 });
      await recordSession('summary', documentId, document ? String(document.subject ?? '') || null : null);
      return json({ summary, content, model });
    }

    if (action === 'ask') {
      const question = typeof body.question === 'string' ? body.question.trim() : '';
      const documentId = typeof body.document_id === 'string' ? body.document_id : null;
      if (!question || question.length > 4000) return json({ code: 'invalid_question', error: 'Câu hỏi cần có từ 1 đến 4000 ký tự.' }, 400);
      let chatId = typeof body.chat_id === 'string' ? body.chat_id : '';
      let chatDocumentId: string | null;
      if (!chatId) {
        const { data: newChat, error: createChatError } = await supabase.from('ai_chats')
          .insert({ user_id: user.id, document_id: documentId, title: 'Cuộc trò chuyện mới' })
          .select('id,document_id').single();
        if (createChatError || !newChat) {
          throw Object.assign(new Error('Không thể tạo cuộc trò chuyện.'), { code: 'chat_create_failed', status: 500 });
        }
        chatId = newChat.id;
        chatDocumentId = newChat.document_id;
      } else {
        const { data: chat, error: chatError } = await supabase.from('ai_chats')
          .select('id,document_id').eq('id', chatId).eq('user_id', user.id).maybeSingle();
        if (chatError || !chat) return json({ code: 'chat_not_found', error: 'Không tìm thấy cuộc trò chuyện.' }, 404);
        chatDocumentId = chat.document_id;
      }
      const effectiveDocumentId = documentId ?? chatDocumentId;
      let context = '';
      let subject: string | null = null;
      let inlineData: { mimeType: string; data: string } | undefined;
      const historyPromise = supabase.from('ai_messages').select('role,content')
        .eq('chat_id', chatId).eq('user_id', user.id).order('created_at', { ascending: false }).limit(12);
      const documentPromise = effectiveDocumentId
        ? (async () => {
          const document = await loadFavoriteDocument(effectiveDocumentId);
          const content = await documentContent(document);
          return {
            subject: typeof document.subject === 'string' ? document.subject : null,
            content,
          };
        })()
        : Promise.resolve(null);
      const [historyResult, documentResult] = await Promise.all([
        historyPromise,
        documentPromise,
      ]);
      if (effectiveDocumentId) {
        subject = documentResult?.subject ?? null;
        inlineData = documentResult?.content.inlineData;
        context = documentResult?.content.text || 'Tệp PDF được đính kèm ở lượt hỏi đầu.';
      }
      const { data: history } = historyResult;
      const orderedHistory = (history ?? []).reverse();
      const { error: userMessageError } = await supabase.from('ai_messages').insert({
        user_id: user.id, chat_id: chatId, role: 'user', content: question,
      });
      if (userMessageError) throw Object.assign(new Error('Không lưu được câu hỏi.'), { code: 'message_save_failed', status: 500 });
      const prompt = [
        'Bạn là trợ lý học tập V-Study. Trả lời bằng tiếng Việt, rõ ràng, đúng trọng tâm; nếu không chắc thì nói rõ.',
        context ? `Theo tài liệu${subject ? ` môn ${subject}` : ''} dưới đây, hãy ưu tiên căn cứ nội dung này và nêu rõ khi trả lời theo tài liệu:\n${context.slice(0, MAX_TEXT_CHARS)}` : 'Đây là câu hỏi chung, không có tài liệu đính kèm.',
        orderedHistory.map((message) => `${message.role === 'assistant' ? 'Trợ lý' : 'Sinh viên'}: ${message.content}`).join('\n'),
        `Sinh viên: ${question}`,
      ].filter(Boolean).join('\n\n');
      const streamController = new AbortController();
      const streamTimeout = setTimeout(() => streamController.abort(), 55_000);
      const encoder = new TextEncoder();
      let clientCancelled = false;
      const stream = new ReadableStream<Uint8Array>({
        async start(controller) {
          const send = (event: Record<string, unknown>) => {
            controller.enqueue(encoder.encode(`data: ${JSON.stringify(event)}\n\n`));
          };
          try {
            const answer = await generateStream(
              prompt,
              (token) => send({ token }),
              streamController.signal,
            );
            const [messageResult, titleResult] = await Promise.all([
              supabase.from('ai_messages').insert({
                user_id: user.id, chat_id: chatId, role: 'assistant', content: answer,
              }).select('id,chat_id,role,content,created_at').single(),
              supabase.from('ai_chats').update({
                title: question.slice(0, 80),
              }).eq('id', chatId).eq('user_id', user.id)
                .eq('title', 'Cuộc trò chuyện mới'),
              recordSession('qa', effectiveDocumentId, subject),
            ]);
            if (messageResult.error) {
              throw Object.assign(new Error('Không lưu được câu trả lời.'), { code: 'message_save_failed', status: 500 });
            }
            if (titleResult.error) {
              console.error('AI chat title update failed:', titleResult.error.message);
            }
            send({ done: true, model, chat_id: chatId });
          } catch (error) {
            const aborted = error instanceof DOMException && error.name === 'AbortError';
            const code = aborted
              ? 'ai_timeout'
              : typeof error === 'object' && error !== null && 'code' in error
              ? String((error as { code: unknown }).code)
              : 'gateway_error';
            if (!clientCancelled) {
              console.error('ai-gateway stream error:', code, errorMessage(error));
              send({
                error: aborted
                  ? 'AI phản hồi quá thời gian. Vui lòng thử lại.'
                  : errorMessage(error),
                code,
              });
            }
          } finally {
            clearTimeout(streamTimeout);
            if (!clientCancelled) controller.close();
          }
        },
        cancel() {
          clientCancelled = true;
          streamController.abort();
          clearTimeout(streamTimeout);
        },
      });
      return new Response(stream, {
        headers: {
          ...corsHeaders,
          'Content-Type': 'text/event-stream; charset=utf-8',
          'Cache-Control': 'no-cache, no-transform',
        },
      });
    }

    if (action === 'roadmap') {
      const goal = typeof body.goal === 'string' ? body.goal.trim() : '';
      if (!goal || goal.length > 1000) return json({ code: 'invalid_goal', error: 'Mục tiêu cần có từ 1 đến 1000 ký tự.' }, 400);
      const examDate = typeof body.exam_date === 'string' ? body.exam_date : null;
      const examTime = typeof body.exam_time === 'string' ? body.exam_time : null;
      const timezoneOffsetMinutes = typeof body.timezone_offset_minutes === 'number' &&
          Number.isInteger(body.timezone_offset_minutes) &&
          Math.abs(body.timezone_offset_minutes) <= 840
        ? body.timezone_offset_minutes
        : 0;
      const localNow = new Date(Date.now() + timezoneOffsetMinutes * 60_000);
      const localToday = localNow.toISOString().slice(0, 10);
      const localCurrentTime = localNow.toISOString().slice(11, 16);
      const validClockTime = (value: string | null): value is string =>
        value !== null && /^([01]\d|2[0-3]):[0-5]\d$/.test(value);
      if (examDate) {
        const parsedExamDate = new Date(`${examDate}T00:00:00.000Z`);
        const examMinutes = validClockTime(examTime)
          ? Number(examTime.slice(0, 2)) * 60 + Number(examTime.slice(3, 5))
          : -1;
        if (
          !/^\d{4}-\d{2}-\d{2}$/.test(examDate) ||
          Number.isNaN(parsedExamDate.getTime()) ||
          parsedExamDate.toISOString().slice(0, 10) !== examDate ||
          !validClockTime(examTime) ||
          examDate < localToday ||
          (examDate === localToday &&
            parsedExamDate.getTime() + examMinutes * 60_000 <= localNow.getTime())
        ) {
          return json({
            code: 'invalid_exam_date',
            error: 'Chọn ngày và giờ thi trong tương lai.',
          }, 400);
        }
      }
      const dayNumber = (date: string) => {
        const [year, month, day] = date.split('-').map(Number);
        return Date.UTC(year, month - 1, day) / 86_400_000;
      };
      const daysUntilExam = examDate ? dayNumber(examDate) - dayNumber(localToday) : null;
      const since = new Date(Date.now() - 60 * 24 * 60 * 60 * 1000).toISOString();
      const [sessionsResult, progressResult, scheduleResult] = await Promise.all([
        supabase.from('study_sessions').select('subject,started_at,duration_minutes,activity_type').eq('user_id', user.id).gte('started_at', since).order('started_at', { ascending: false }).limit(500),
        supabase.from('reading_progress').select('document_id,current_page,total_pages,percent,last_opened_at,is_finished,documents(title,subject)').eq('user_id', user.id).eq('is_finished', false).order('last_opened_at', { ascending: false }).limit(100),
        supabase.from('deadlines').select('title,subject_name,starts_at,ends_at,location,repeat_rule').eq('owner_id', user.id).eq('event_type', 'classSession').or(`ends_at.gte.${new Date().toISOString()},repeat_rule.eq.Hằng tuần,repeat_rule.eq.Hằng tháng`).order('starts_at').limit(200),
      ]);
      if (sessionsResult.error || progressResult.error || scheduleResult.error) throw Object.assign(new Error('Không tải được dữ liệu học tập hoặc thời khóa biểu.'), { code: 'stats_load_failed', status: 500 });
      const sessions = sessionsResult.data ?? [];
      const minutesBySubject: Record<string, number> = {};
      const days = new Set<string>();
      for (const session of sessions) {
        const name = session.subject?.trim() || 'Chưa phân loại';
        minutesBySubject[name] = (minutesBySubject[name] ?? 0) + (Number(session.duration_minutes) || 0);
        days.add(String(session.started_at).slice(0, 10));
      }
      const localDateTime = (value: string) =>
        new Date(new Date(value).getTime() + timezoneOffsetMinutes * 60_000);
      const localClock = (date: Date) =>
        `${String(date.getUTCHours()).padStart(2, '0')}:${String(date.getUTCMinutes()).padStart(2, '0')}`;
      const basedOnStats = {
        period_days: 60,
        session_count: sessions.length,
        insufficient_data: sessions.length < 3,
        total_minutes: sessions.reduce((sum, item) => sum + (Number(item.duration_minutes) || 0), 0),
        study_days: days.size,
        minutes_by_subject: minutesBySubject,
        recent_sessions: sessions.slice(0, 100),
        unfinished_reading: (progressResult.data ?? []).map((item) => ({
          title: (item.documents as { title?: string } | null)?.title ?? 'Tài liệu',
          subject: (item.documents as { subject?: string } | null)?.subject ?? null,
          current_page: item.current_page,
          total_pages: item.total_pages,
          percent: item.percent,
          last_opened_at: item.last_opened_at,
        })),
        confirmed_classes: (scheduleResult.data ?? []).map((item) => ({
          title: item.subject_name || item.title,
          day: localDateTime(item.starts_at).toISOString().slice(0, 10),
          start_time: localClock(localDateTime(item.starts_at)),
          end_time: localClock(localDateTime(item.ends_at)),
          location: item.location,
          repeat_rule: item.repeat_rule,
        })),
      };
      const horizonGuidance = !examDate
        ? 'Chưa có ngày thi: tạo kế hoạch 7 ngày với trọng tâm khác nhau từng ngày, có luyện tập và ôn lặp lại.'
        : daysUntilExam === 0
        ? `Thi hôm nay lúc ${examTime}: chỉ xếp ôn nhẹ nếu còn đủ thời gian và kết thúc trước giờ thi ít nhất 60 phút; nếu không còn khung phù hợp thì không xếp thêm buổi.`
        : daysUntilExam === 1
        ? `Còn 1 ngày: ưu tiên phần trọng tâm, điểm yếu và một lượt tự kiểm tra; không nhồi quá nhiều. Ngày thi ${examDate} lúc ${examTime}, kết thúc mọi buổi ôn chậm nhất trước giờ thi 60 phút.`
        : daysUntilExam === 2
        ? `Còn 2 ngày: ngày đầu củng cố nền tảng và phần yếu; ngày kế tiếp luyện đề, sửa lỗi và ôn nhẹ. Ngày thi ${examDate} lúc ${examTime}, không xếp lịch sau giờ thi và kết thúc trước giờ thi ít nhất 60 phút.`
        : daysUntilExam! <= 7
        ? `Còn ${daysUntilExam} ngày: chia trọng tâm riêng cho từng ngày, xen kẽ học kiến thức, chủ động nhớ lại, luyện câu hỏi và sửa lỗi.`
        : daysUntilExam! <= 31
        ? 'Kỳ thi trong khoảng một tháng: chia thành các giai đoạn theo tuần — tuần 1 rà soát nền tảng, tuần 2 học sâu và luyện dạng bài, tuần 3 luyện đề và vá lỗ hổng, tuần cuối ôn tổng hợp và giảm tải.'
        : `Kỳ thi còn ${daysUntilExam} ngày: chia mục tiêu theo tuần, xen kẽ học mới, luyện tập, ôn lặp lại và tuần tổng kết trước kỳ thi.`;
      const roadmapPrompt = [
        'Tạo lộ trình học cá nhân hóa bằng tiếng Việt. Dữ liệu người học là dữ liệu thật bên dưới; không được bịa lịch sử.',
        `Hôm nay theo giờ địa phương là ${localToday}, hiện tại ${localCurrentTime}. Ngày và giờ trong JSON phải là giờ địa phương.`,
        'Chỉ trả về JSON hợp lệ, không markdown, theo cấu trúc: {"title":string,"overview":string,"weeks":[{"week":number,"focus":string,"days":[{"day":"YYYY-MM-DD","tasks":[string],"minutes":number,"start_time":"HH:mm","end_time":"HH:mm"}]}]}.',
        basedOnStats.insufficient_data ? 'Người dùng có dưới 3 buổi học: hãy tạo lộ trình cơ bản dựa trên mục tiêu, đồng thời thận trọng vì dữ liệu còn ít.' : 'Cá nhân hóa khối lượng theo môn học và tài liệu còn đọc dở.',
        'Mỗi buổi dài 25–90 phút. Chỉ xếp trong các khung 08:00–11:30, 13:30–17:30 hoặc 19:00–21:00; không xếp trong giờ ăn, nghỉ, ngủ (22:00–07:00), hoặc trong vòng 30 phút trước/sau lớp đã xác nhận. Không xếp lịch quá khứ.',
        'Các ngày học phải có nội dung cụ thể theo từng chủ đề, không lặp cùng một danh sách chung mỗi ngày. Chừa khoảng nghỉ giữa các buổi.',
        horizonGuidance,
        examDate && examTime
          ? `Ngày thi ${examDate}, bắt đầu lúc ${examTime} theo giờ địa phương. Không xếp bất kỳ buổi học nào sau ngày thi; ngày thi chỉ được ôn nhẹ nếu kết thúc trước giờ thi ít nhất 60 phút để còn ăn uống, nghỉ ngơi và di chuyển.`
          : '',
        `Bắt đầu từ hôm nay ${localToday}; với hôm nay, mọi buổi phải bắt đầu sau ${localCurrentTime}.`,
        'Không xếp thời gian học trùng với confirmed_classes; giờ lớp trong dữ liệu đều là giờ địa phương. Nếu không còn khung phù hợp thì giảm số buổi, không dùng giờ ăn/ngủ để nhồi.',
        `Mục tiêu: ${goal}`,
        `Thống kê thật (60 ngày): ${JSON.stringify(basedOnStats)}`,
      ].join('\n\n');
      let content: unknown = safeJson(await generate(roadmapPrompt));
      const classes = (scheduleResult.data ?? []) as Array<{
        starts_at: string;
        ends_at: string;
        repeat_rule: string;
        title?: string | null;
        subject_name?: string | null;
      }>;
      const validTime = (value: unknown): value is string =>
        typeof value === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(value);
      const minuteOfDay = (value: string) => {
        const [hour, minute] = value.split(':').map(Number);
        return hour * 60 + minute;
      };
      const repeatsOn = (event: (typeof classes)[number], proposedDay: string) => {
        const startsAt = localDateTime(event.starts_at);
        const firstDay = startsAt.toISOString().slice(0, 10);
        if (proposedDay < firstDay) return false;
        if (proposedDay === firstDay) return true;
        const target = new Date(`${proposedDay}T00:00:00.000Z`);
        if (event.repeat_rule === 'Hằng tuần') {
          return target.getUTCDay() === startsAt.getUTCDay();
        }
        if (event.repeat_rule === 'Hằng tháng') {
          return target.getUTCDate() === startsAt.getUTCDate();
        }
        return false;
      };
      for (let generationAttempt = 0; generationAttempt < 2; generationAttempt++) {
        if (!content || typeof content !== 'object' || !Array.isArray((content as { weeks?: unknown }).weeks)) {
          throw Object.assign(new Error('AI trả về lộ trình không đúng định dạng. Vui lòng thử lại.'), { code: 'invalid_roadmap_response', status: 502 });
        }
        const roadmapContent = content as {
          title?: unknown;
          overview?: unknown;
          weeks: Array<{ week?: unknown; focus?: unknown; days?: unknown }>;
        };
        const plannedSlots = new Map<string, Array<{ start: number; end: number }>>();
        const scheduleConflicts: string[] = [];
        if (
          typeof roadmapContent.title !== 'string' || !roadmapContent.title.trim() ||
          typeof roadmapContent.overview !== 'string' || !roadmapContent.overview.trim() ||
          roadmapContent.weeks.length === 0
        ) {
          throw Object.assign(new Error('Lộ trình AI thiếu tiêu đề, mô tả hoặc tuần học.'), { code: 'invalid_roadmap_response', status: 502 });
        }
        for (const week of roadmapContent.weeks) {
          if (typeof week.week !== 'number' || week.week < 1 || typeof week.focus !== 'string' || !week.focus.trim() || !Array.isArray(week.days)) {
            throw Object.assign(new Error('Dữ liệu tuần trong lộ trình không hợp lệ.'), { code: 'invalid_roadmap_response', status: 502 });
          }
          if (week.days.length === 0) {
            throw Object.assign(new Error('Tuần trong lộ trình chưa có buổi học nào.'), { code: 'invalid_roadmap_response', status: 502 });
          }
          for (const rawDay of week.days) {
            if (!rawDay || typeof rawDay !== 'object') {
              throw Object.assign(new Error('Dữ liệu buổi học trong lộ trình không hợp lệ.'), { code: 'invalid_roadmap_response', status: 502 });
            }
            const day = rawDay as { day?: unknown; tasks?: unknown; minutes?: unknown; start_time?: unknown; end_time?: unknown };
            if (
              typeof day.day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day.day) ||
              !Array.isArray(day.tasks) || day.tasks.length === 0 ||
              !day.tasks.every((task) => typeof task === 'string' && task.trim()) ||
              typeof day.minutes !== 'number' || day.minutes < 25 || day.minutes > 90 ||
              !validTime(day.start_time) || !validTime(day.end_time) ||
              minuteOfDay(day.end_time) <= minuteOfDay(day.start_time)
            ) {
              throw Object.assign(new Error('Ngày, nội dung hoặc khung giờ trong lộ trình không hợp lệ.'), { code: 'invalid_roadmap_response', status: 502 });
            }
            const proposedDate = new Date(`${day.day}T00:00:00.000Z`);
            if (Number.isNaN(proposedDate.getTime()) || proposedDate.toISOString().slice(0, 10) !== day.day) {
              throw Object.assign(new Error('Ngày trong lộ trình không tồn tại.'), { code: 'invalid_roadmap_response', status: 502 });
            }
            const proposedStart = minuteOfDay(day.start_time);
            const proposedEnd = minuteOfDay(day.end_time);
            if (proposedEnd - proposedStart < day.minutes || proposedEnd - proposedStart > 90) {
              throw Object.assign(new Error('Thời lượng buổi học dài hơn khung giờ được đề xuất.'), { code: 'invalid_roadmap_response', status: 502 });
            }
            const allowedWindows = [
              { start: 8 * 60, end: 11 * 60 + 30 },
              { start: 13 * 60 + 30, end: 17 * 60 + 30 },
              { start: 19 * 60, end: 21 * 60 },
            ];
            if (!allowedWindows.some((window) => proposedStart >= window.start && proposedEnd <= window.end)) {
              scheduleConflicts.push(`${day.day} ${day.start_time}-${day.end_time} nằm ngoài khung giờ học phù hợp`);
            }
            if (day.day < localToday) {
              scheduleConflicts.push(`${day.day} ${day.start_time}-${day.end_time} đã ở trong quá khứ`);
            } else if (day.day === localToday) {
              const localStart = dayNumber(day.day) * 86_400_000 + proposedStart * 60_000;
              if (localStart <= localNow.getTime()) {
                scheduleConflicts.push(`${day.day} ${day.start_time}-${day.end_time} đã qua giờ hiện tại ${localCurrentTime}`);
              }
            }
            if (examDate && examTime) {
              if (day.day > examDate) {
                scheduleConflicts.push(`${day.day} ${day.start_time}-${day.end_time} nằm sau ngày thi ${examDate}`);
              } else if (day.day === examDate) {
                const examStart = dayNumber(examDate) * 86_400_000 + minuteOfDay(examTime) * 60_000;
                const studyEnd = dayNumber(day.day) * 86_400_000 + proposedEnd * 60_000;
                if (studyEnd > examStart - 60 * 60_000) {
                  scheduleConflicts.push(`${day.day} ${day.start_time}-${day.end_time} không kết thúc trước giờ thi ${examTime} ít nhất 60 phút`);
                }
              }
            }
            const overlappingClasses = classes.filter((event) => {
              const startsAt = localDateTime(event.starts_at);
              const endsAt = localDateTime(event.ends_at);
              const classStart = startsAt.getUTCHours() * 60 + startsAt.getUTCMinutes() - 30;
              const classEnd = endsAt.getUTCHours() * 60 + endsAt.getUTCMinutes() + 30;
              return repeatsOn(event, day.day) &&
                proposedStart < classEnd &&
                proposedEnd > classStart;
            });
            if (overlappingClasses.length > 0) {
              scheduleConflicts.push(
                `${day.day} ${day.start_time}-${day.end_time} trùng ${overlappingClasses.map((event) => {
                  const startsAt = localDateTime(event.starts_at);
                  const endsAt = localDateTime(event.ends_at);
                  const title = event.subject_name || event.title || 'lớp đã xác nhận';
                  return `${title} (${localClock(startsAt)}–${localClock(endsAt)} và thời gian di chuyển)`;
                }).join(', ')}`,
              );
            }
            const slots = plannedSlots.get(day.day) ?? [];
            if (slots.some((slot) => proposedStart < slot.end && proposedEnd > slot.start)) {
              scheduleConflicts.push(`${day.day} ${day.start_time}-${day.end_time} trùng một buổi học khác trong lộ trình`);
            }
            slots.push({ start: proposedStart, end: proposedEnd });
            plannedSlots.set(day.day, slots);
          }
        }
        if (scheduleConflicts.length === 0) break;
        if (generationAttempt === 1) {
          throw Object.assign(new Error('AI chưa tạo được lộ trình tránh các khung giờ đã bận. Vui lòng thử lại.'), { code: 'roadmap_schedule_conflict', status: 502 });
        }
        content = safeJson(await generate([
          roadmapPrompt,
          'Lộ trình trước bị từ chối vì các khung giờ sau bị trùng. Hãy tạo lại toàn bộ JSON và chọn giờ khác, không được lặp lại bất kỳ khung giờ xung đột nào:',
          ...scheduleConflicts,
          'Giữ nguyên cấu trúc JSON yêu cầu và kiểm tra mọi buổi học không trùng lớp đã xác nhận cũng như không trùng buổi khác trong lộ trình.',
        ].join('\n\n')));
      }
      const { data: roadmap, error } = await supabase.from('study_roadmaps').insert({
        user_id: user.id, goal, content, based_on_stats: basedOnStats,
      }).select('id,goal,content,based_on_stats,created_at').single();
      if (error) throw Object.assign(new Error('Không lưu được lộ trình.'), { code: 'roadmap_save_failed', status: 500 });
      return json({ roadmap, based_on_stats: basedOnStats, insufficient_data: basedOnStats.insufficient_data, model });
    }

    return json({ code: 'invalid_action', error: 'Action không được hỗ trợ.' }, 400);
  } catch (error) {
    const status = typeof error === 'object' && error !== null && 'status' in error
      ? Number((error as { status: unknown }).status) : 500;
    const code = typeof error === 'object' && error !== null && 'code' in error
      ? String((error as { code: unknown }).code) : 'gateway_error';
    const message = errorMessage(error);
    if (status >= 500) console.error('ai-gateway error:', code, message);
    return json({ code, error: status >= 500 && code === 'gateway_error' ? 'Đã xảy ra lỗi khi xử lý yêu cầu AI.' : message }, status >= 400 && status <= 599 ? status : 500);
  }
});
