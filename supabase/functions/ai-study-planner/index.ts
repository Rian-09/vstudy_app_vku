import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

type JsonRecord = Record<string, unknown>;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: JsonRecord, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function record(value: unknown): JsonRecord {
  if (Array.isArray(value)) return record(value[0]);
  return value !== null && typeof value === "object"
    ? value as JsonRecord
    : {};
}

function text(value: unknown, maximum = 240): string {
  if (typeof value !== "string") return "";
  return value.replace(/[\u0000-\u001f\u007f]/g, " ").trim().slice(0, maximum);
}

function dateOnly(value: Date): string {
  return `${value.getFullYear()}-${String(value.getMonth() + 1).padStart(2, "0")}-${String(value.getDate()).padStart(2, "0")}`;
}

function timeValue(value: unknown): string {
  const parsed = typeof value === "string" && /^\d{2}:\d{2}$/.test(value)
    ? value
    : "19:00";
  const [hours, minutes] = parsed.split(":").map(Number);
  if (hours < 6 || hours > 21 || minutes > 59) return "19:00";
  return parsed;
}

function integerInRange(value: unknown, minimum: number, maximum: number): number {
  if (typeof value !== "number" || !Number.isFinite(value)) return minimum;
  return Math.max(minimum, Math.min(maximum, Math.round(value)));
}

function outputSchema() {
  return {
    type: "OBJECT",
    properties: {
      title: { type: "STRING" },
      dailyPlan: {
        type: "ARRAY",
        items: {
          type: "OBJECT",
          properties: {
            date: { type: "STRING" },
            items: {
              type: "ARRAY",
              items: {
                type: "OBJECT",
                properties: {
                  title: { type: "STRING" },
                  subject: { type: "STRING" },
                  startTime: { type: "STRING" },
                  durationMinutes: { type: "INTEGER" },
                  reason: { type: "STRING" },
                  relatedDeadlineId: { type: "STRING", nullable: true },
                },
                required: [
                  "title",
                  "subject",
                  "startTime",
                  "durationMinutes",
                  "reason",
                  "relatedDeadlineId",
                ],
              },
            },
          },
          required: ["date", "items"],
        },
      },
      deadlineAnalysis: {
        type: "ARRAY",
        items: {
          type: "OBJECT",
          properties: {
            deadlineId: { type: "STRING" },
            urgency: { type: "STRING" },
            advice: { type: "STRING" },
          },
          required: ["deadlineId", "urgency", "advice"],
        },
      },
      recommendedQuizzes: {
        type: "ARRAY",
        items: {
          type: "OBJECT",
          properties: { id: { type: "STRING" }, reason: { type: "STRING" } },
          required: ["id", "reason"],
        },
      },
      suitableDocuments: {
        type: "ARRAY",
        items: {
          type: "OBJECT",
          properties: { id: { type: "STRING" }, reason: { type: "STRING" } },
          required: ["id", "reason"],
        },
      },
    },
    required: [
      "title",
      "dailyPlan",
      "deadlineAnalysis",
      "recommendedQuizzes",
      "suitableDocuments",
    ],
  };
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed." }, 405);

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return jsonResponse({ error: "Authentication is required." }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const geminiKey = Deno.env.get("GEMINI_API_KEY");
  if (!supabaseUrl || !anonKey || !geminiKey) {
    console.error("AI planner server configuration is incomplete.");
    return jsonResponse({ error: "AI planner is not configured." }, 503);
  }

  const token = authorization.slice("Bearer ".length);
  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await supabase.auth.getUser(token);
  if (authError || !authData.user) {
    return jsonResponse({ error: "The session is invalid or expired." }, 401);
  }
  const ownerId = authData.user.id;

  let requestContext: JsonRecord;
  try {
    const body = await request.json();
    requestContext = body !== null && typeof body === "object"
      ? body as JsonRecord
      : {};
  } catch {
    return jsonResponse({ error: "Request body must be valid JSON." }, 400);
  }
  const localDate = text(requestContext.localDate, 10);
  const timezoneOffset = requestContext.timeZoneOffsetMinutes;
  if (
    !/^\d{4}-\d{2}-\d{2}$/.test(localDate) ||
    typeof timezoneOffset !== "number" ||
    !Number.isInteger(timezoneOffset) ||
    timezoneOffset < -840 ||
    timezoneOffset > 840 ||
    Object.keys(requestContext).some((key) =>
      key !== "localDate" && key !== "timeZoneOffsetMinutes"
    )
  ) {
    return jsonResponse({ error: "Only a local date and timezone offset may be supplied." }, 400);
  }

  const [deadlineResult, attemptResult, quizResult, documentResult, subjectResult] =
    await Promise.all([
      supabase.from("deadlines")
        .select("id,title,due_at,priority,subjects(name,credits)")
        .eq("owner_id", ownerId)
        .neq("status", "done")
        .gte("due_at", new Date().toISOString())
        .order("due_at", { ascending: true })
        .limit(100),
      supabase.from("quiz_attempts")
        .select("quiz_id,completed_at,score,quizzes(title,subjects(name))")
        .eq("owner_id", ownerId)
        .not("completed_at", "is", null)
        .order("completed_at", { ascending: false })
        .limit(50),
      supabase.from("quizzes")
        .select("id,title,subjects(name)")
        .eq("is_published", true)
        .limit(200),
      supabase.from("documents")
        .select("id,title,subjects(name)")
        .eq("is_published", true)
        .limit(200),
      supabase.from("subjects")
        .select("credits")
        .eq("is_active", true),
    ]);

  const sourceResults = [
    deadlineResult,
    attemptResult,
    quizResult,
    documentResult,
    subjectResult,
  ];
  const failedQuery = sourceResults.find((result) => result.error);
  if (failedQuery?.error) {
    console.error("AI planner could not load authenticated study data.", failedQuery.error.message);
    return jsonResponse({ error: "Could not load study data for the AI plan." }, 500);
  }

  const deadlines = deadlineResult.data ?? [];
  const attempts = attemptResult.data ?? [];
  const quizzes = quizResult.data ?? [];
  const documents = documentResult.data ?? [];
  const totalCredits = (subjectResult.data ?? []).reduce(
    (total, subject) => total + Number(subject.credits ?? 0),
    0,
  );
  const planContext = {
    deadlines: deadlines.map((item) => ({
      id: item.id,
      title: item.title,
      dueAt: item.due_at,
      priority: item.priority,
      subject: text(record(item.subjects).name, 120),
      credits: Number(record(item.subjects).credits ?? 0),
    })),
    quizResults: attempts.map((attempt) => ({
      quizId: attempt.quiz_id,
      completedAt: attempt.completed_at,
      score: attempt.score,
      subject: text(record(record(attempt.quizzes).subjects).name, 120),
    })),
    quizzes: quizzes.map((quiz) => ({
      id: quiz.id,
      title: quiz.title,
      subject: text(record(quiz.subjects).name, 120),
    })),
    documents: documents.map((document) => ({
      id: document.id,
      title: document.title,
      subject: text(record(document.subjects).name, 120),
    })),
    totalCredits,
  };

  const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-2.5-flash";
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 20_000);
  let generated: unknown;
  try {
    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": geminiKey,
        },
        signal: controller.signal,
        body: JSON.stringify({
          systemInstruction: {
            parts: [{
              text: "Bạn là trợ lý lập kế hoạch học tập. Chỉ dùng dữ liệu được cung cấp, không bịa deadline, quiz hoặc tài liệu. Lập lịch trong 7 ngày tới theo giờ địa phương; ưu tiên deadline gần và môn có điểm quiz thấp. Chỉ trả JSON đúng schema.",
            }],
          },
          contents: [{
            role: "user",
            parts: [{
              text: JSON.stringify({
                localDate,
                timeZoneOffsetMinutes: timezoneOffset,
                studyData: planContext,
                instructions:
                  "Tạo phiên học khả thi, mỗi phiên 25-90 phút. Chỉ tham chiếu ID có trong dữ liệu. Trả lời bằng tiếng Việt.",
              }),
            }],
          }],
          generationConfig: {
            responseMimeType: "application/json",
            responseSchema: outputSchema(),
            temperature: 0.3,
          },
        }),
      },
    );
    if (!geminiResponse.ok) {
      console.error("Gemini request failed with status", geminiResponse.status);
      return jsonResponse({ error: "Gemini could not generate a study plan." }, 502);
    }
    const result = await geminiResponse.json();
    const candidates = Array.isArray(record(result).candidates)
      ? record(result).candidates as unknown[]
      : [];
    const firstCandidate = record(candidates[0]);
    const parts = record(firstCandidate.content).parts;
    const textPart = Array.isArray(parts)
      ? (parts as unknown[]).map((part) => text(record(part).text, 20_000)).join("")
      : "";
    if (!textPart) throw new Error("Gemini returned empty content.");
    generated = JSON.parse(textPart);
  } catch (error) {
    console.error("Gemini plan generation failed.", error);
    return jsonResponse({ error: "AI plan generation failed or timed out." }, 502);
  } finally {
    clearTimeout(timeout);
  }

  const ai = record(generated);
  const validDeadlineIds = new Set(deadlines.map((item) => item.id));
  const deadlineById = new Map(deadlines.map((item) => [item.id, item]));
  const quizById = new Map(quizzes.map((item) => [item.id, item]));
  const documentById = new Map(documents.map((item) => [item.id, item]));
  const today = new Date(`${localDate}T00:00:00Z`);
  const latestDate = new Date(today.getTime() + 7 * 24 * 60 * 60 * 1000);
  const dailyPlan = Array.isArray(ai.dailyPlan)
    ? (ai.dailyPlan as unknown[]).slice(0, 7).flatMap((rawDay) => {
      const day = record(rawDay);
      const date = typeof day.date === "string" ? new Date(`${day.date}T00:00:00`) : null;
      if (!date || Number.isNaN(date.getTime()) || date < new Date(dateOnly(today)) || date > latestDate) return [];
      const items = Array.isArray(day.items) ? day.items.slice(0, 6) : [];
      return [{
        date: dateOnly(date),
        items: items.map((rawItem) => {
          const item = record(rawItem);
          const relatedId = typeof item.relatedDeadlineId === "string" &&
              validDeadlineIds.has(item.relatedDeadlineId)
            ? item.relatedDeadlineId
            : null;
          return {
            title: text(item.title, 160) || "Ôn tập",
            subject: text(item.subject, 120),
            startTime: timeValue(item.startTime),
            durationMinutes: integerInRange(item.durationMinutes, 25, 90),
            reason: text(item.reason, 300),
            relatedDeadlineId: relatedId,
          };
        }),
      }];
    })
    : [];
  const deadlineAnalysis = Array.isArray(ai.deadlineAnalysis)
    ? (ai.deadlineAnalysis as unknown[]).flatMap((raw) => {
      const item = record(raw);
      const deadlineId = text(item.deadlineId, 80);
      const deadline = deadlineById.get(deadlineId);
      if (!deadline) return [];
      const urgency = ["low", "medium", "high"].includes(String(item.urgency))
        ? String(item.urgency)
        : "medium";
      return [{
        deadlineId,
        title: deadline.title,
        dueAt: deadline.due_at,
        urgency,
        advice: text(item.advice, 300),
      }];
    })
    : [];
  const recommendations = (
    source: unknown,
    allowed: Map<string, { id: string; title: string; subjects: unknown }>,
  ) => Array.isArray(source)
    ? (source as unknown[]).flatMap((raw) => {
      const item = record(raw);
      const id = text(item.id, 80);
      const content = allowed.get(id);
      if (!content) return [];
      return [{
        id,
        title: content.title,
        subject: text(record(content.subjects).name, 120),
        reason: text(item.reason, 300),
      }];
    }).slice(0, 10)
    : [];

  if (
    typeof ai.title !== "string" ||
    !Array.isArray(ai.dailyPlan) ||
    !Array.isArray(ai.deadlineAnalysis) ||
    !Array.isArray(ai.recommendedQuizzes) ||
    !Array.isArray(ai.suitableDocuments)
  ) {
    return jsonResponse({ error: "Gemini returned a plan with an invalid structure." }, 502);
  }

  const plan = {
    title: text(ai.title, 120) || "Lộ trình học cá nhân",
    generatedAt: new Date().toISOString(),
    dailyPlan,
    deadlineAnalysis,
    recommendedQuizzes: recommendations(ai.recommendedQuizzes, quizById),
    suitableDocuments: recommendations(ai.suitableDocuments, documentById),
  };
  const sourceSnapshot = {
    deadlineIds: deadlines.map((item) => item.id),
    quizAttemptCount: attempts.length,
    publishedQuizIds: quizzes.map((item) => item.id),
    publishedDocumentIds: documents.map((item) => item.id),
    totalCredits,
  };

  const { error: archiveError } = await supabase
    .from("ai_plans")
    .update({ status: "archived" })
    .eq("owner_id", ownerId)
    .eq("status", "active");
  if (archiveError) {
    console.error("Could not archive previous AI plans.", archiveError.message);
    return jsonResponse({ error: "Could not save the new study plan." }, 500);
  }

  const { data: savedPlan, error: saveError } = await supabase
    .from("ai_plans")
    .insert({
      owner_id: ownerId,
      title: plan.title,
      plan_json: plan,
      source_snapshot: sourceSnapshot,
      status: "active",
    })
    .select("id")
    .single();
  if (saveError || !savedPlan) {
    console.error("Could not persist AI plan.", saveError?.message);
    return jsonResponse({ error: "Could not save the new study plan." }, 500);
  }

  return jsonResponse({ id: savedPlan.id, plan });
});
