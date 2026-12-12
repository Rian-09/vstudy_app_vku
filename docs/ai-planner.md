# AI study planner

The roadmap screen invokes the `ai-study-planner` Supabase Edge Function. The
Gemini API key is only read by the function; it is never passed to or stored in
the Flutter app.

## Configure and deploy

1. Set the Gemini key as a Supabase Function secret using your secret manager
   or terminal. Do not add it to `.env` files tracked by Git, app build defines,
   or Flutter source:

   ```sh
   supabase secrets set GEMINI_API_KEY=<your-gemini-api-key>
   ```

   The function uses `gemini-2.5-flash` by default. To use another supported
   Gemini model, set the server-side `GEMINI_MODEL` secret.
2. Deploy the function with JWT verification enabled:

   ```sh
   supabase functions deploy ai-study-planner
   ```

   Supabase injects `SUPABASE_URL` and `SUPABASE_ANON_KEY` into the Edge
   Function environment. The Flutter app must already be built with
   `SUPABASE_URL` and `SUPABASE_ANON_KEY` dart-defines and the user must be
   signed in.

## Data and fallback behavior

The function validates the caller's access token, then queries deadlines,
quiz attempts, published quizzes, published documents, and active-subject
credit counts through a Supabase client carrying that user's JWT. Row Level
Security remains enabled. It rejects client-supplied study data, bounds the
Gemini response, and only returns quiz/document/deadline IDs present in those
authorized query results. A generated plan is stored in `ai_plans` under the
authenticated owner; earlier active plans are archived.

The app caches the latest plan per authenticated owner in Drift. If the
function is unavailable or times out, the app first shows that owner's cached
plan; if no cache exists, it builds a deterministic seven-day plan from
locally cached deadlines and quiz results. The screen identifies cached or
fallback results and permits each recommended study session to be added to the
existing schedule.

Drift schema version 6 adds `cached_ai_study_plans`. Its upgrade does not clear
existing offline documents, schedules, or quiz data.
