# Gemini AI integration, security and verification (updated 2026-12-22)

## 1. Direct mobile-to-Gemini architecture (no intermediary server)

- **There is no intermediate server, proxy, backend endpoint, Cloud Function,
  Firebase AI Logic proxy or forwarding layer in the Gemini request flow.**
  The repository has no AI backend at all. `AiService` sends requests directly
  from the Flutter app to
  `https://generativelanguage.googleapis.com/v1beta/...` over HTTPS.
- This direct client-to-Gemini design is an explicit product decision. No
  server or proxy was added, and none should be reintroduced.
- Gemini is the only implemented AI provider. There is no OpenAI, Groq, or
  automatic provider switching.
- The app uses direct REST calls:
  - Key validation: `GET /v1beta/models` with `x-goog-api-key`.
  - Model generation / question generation / explanations:
    `POST /v1beta/models/{selectedModel}:generateContent` with
    `x-goog-api-key`, UTF-8 JSON body and direct `inlineData` PDF parts.
- API keys are stored only in `flutter_secure_storage` per device user
  (`khiarati.ai.api_key.gemini`), never in source, assets, Git, shared
  preferences, SQLite, logs, backups or error messages. Keys travel only in the
  `x-goog-api-key` header (never in URLs) and are redacted from sanitized error
  details.

### Security disclosure (client-held API key)

The user explicitly chose direct mobile-to-Gemini communication using their own
API key. **An API key stored by or embedded in a client application cannot be
guaranteed secret: it may be extracted from the device or app storage.** This is
a residual risk of the direct architecture and is not solved by secure storage
alone. Practical mitigations applied here:
- the key is the student's own per-device key, not a shared key embedded in the
  APK or committed to Git;
- the key is kept out of source control, logs, error reports, backups and the
  question database;
- requests use HTTPS and the header-only key mechanism;
- error details are sanitized and truncated;
- students should restrict their key in Google Cloud/AI Studio where supported
  (for example API restrictions, quotas, and not sharing keys).
No hidden server was reintroduced to work around this limitation.

## 2. Verified selectable models and removed identifiers

Checked against Google's official documentation on 2026-12-22:
- <https://ai.google.dev/gemini-api/docs/models>
- individual model pages for `gemini-3.8-flash`, `gemini-3.6-flash`,
  `gemini-3.5-flash-lite`
- <https://ai.google.dev/api/generate-content> and
  <https://ai.google.dev/gemini-api/docs/structured-output>

Selectable models are now only the three documented **stable** Flash models that
explicitly support text output, PDF input and structured outputs and match this
app's `generateContent` integration:

| Model code | Status | PDF input | Structured output | Notes |
| --- | --- | --- | --- | --- |
| `gemini-3.8-flash` (default) | Stable | Yes | Yes | Most intelligent Flash; updated Sep 2026 |
| `gemini-3.6-flash` | Stable | Yes | Yes | Previous-generation Flash; updated Jul 2026 |
| `gemini-3.5-flash-lite` | Stable | Yes | Yes | Low-latency/cost-effective Flash-Lite |

Removed from the selectable list (not verified for this generateContent
profile, paid/newer-generation API surface, or deprecated):
- `gemini-4-carbon`, `gemini-4-neon`, `gemini-helium` — newer Gemini 4 models
  whose official structured-output examples use the Interactions API; Carbon is
  also not on the free tier. They are not silently substituted.
- `gemini-2.5-flash` / `gemini-2.5-pro` — deprecated and no longer selectable
  in AI Studio (requests are rerouted by Google to newer models).
- Any invalid/incorrectly named identifiers are rejected before any network call
  with an `unsupportedModel` error. If an old install has a removed model stored,
  it is preserved as the stored value (not silently replaced) and the app asks
  the user to choose a verified model in Settings.

## 3. Connection checks and generation pipeline fixes

The previous single "Test connection" button had two problems:
1. it only sent a probe with JSON response mode and accepted any non-empty
   extracted text, without separating key authentication from actual selected
   model generation or checking blocked/incomplete candidates;
2. actual question generation relied on `responseMimeType` alone (no KQ2 JSON
   schema), sent an unsupported `temperature` parameter to Gemini 3.6+/3.8
   models, accepted thought parts from thinking models as output text, allowed
   inline PDFs up to 20 MB raw (whose base64 exceeds Gemini's request limit),
   and used a strict parser that failed on fenced/prose-wrapped model JSON.

Fixes implemented:
- **Check A — API key validation:** `AiService.validateApiKey` sends
  `GET /v1beta/models` with the saved key. A Gemini key authorizes the Google
  project, not a single model, so this check is model-independent. It reports
  the actual sanitized provider error on failure.
- **Check B — actual model generation test:** `AiService.testModelGeneration`
  sends a minimal real text-generation request to the exact selected model with
  the saved key, with no JSON response mode or unsupported parameters, and
  succeeds only when a non-empty usable text response is returned.
- The Settings UI now has two distinct buttons and two distinct status messages:
  "Validate API key" and "Test model generation".
- Error categories distinguish: missing key, invalid API key, permission/API not
  enabled or restricted key, model not found, unsupported model, quota/rate
  limit, network/timeout, server error, invalid request/unsupported parameters,
  blocked prompt/response, cut-off (`MAX_TOKENS`) response, empty response and
  malformed response. Sanitized provider details are shown for auth/permission
  failures.
- **Request parameters:** removed `temperature` (silently ignored by Gemini 3.6
  Flash and newer per official docs); request uses standard camelCase
  `inlineData` / `mimeType`; UTF-8 body bytes and `Content-Type:
  application/json; charset=utf-8` preserve Arabic text; retry once only for
  transient network/5xx errors (never for auth/model/request errors).
- **Structured output:** question generation uses
  `generationConfig.responseMimeType = application/json` plus
  `responseJsonSchema` matching the exact KQ2 schema (f, n, l, q[i,t,o,a,e])
  for models whose verified profile supports structured output. Plain-text
  operations (connection probe, Explain with AI) omit `generationConfig`.
- **Response parsing:** skips `thought: true` parts, checks
  `promptFeedback.blockReason` and `finishReason`, rejects blocked/incomplete/
  empty/malformed responses explicitly.
- **JSON extraction & validation:** `GeneratedQuestionsParser` extracts the
  first balanced JSON object even when wrapped in Markdown fences/prose, then
  runs the strict KQ2 `ImportParser` (required fields, unique ids, unique
  non-empty options, exact correct answer, explanation). Malformed output can
  never enter the database.
- **PDF size:** raw PDF limit lowered to 10 MB so base64-encoded inline data
  plus prompt stays inside Gemini's request-size limit; the UI shows the limit.
- **Review/save:** validated questions are still reviewed/edited/deleted by the
  user before `ImportService.saveGeneratedLecture` saves them atomically into
  the chosen subject/chapter/lecture. Failed generation preserves form state so
  the user can retry.
- **Explain with AI:** uses the same direct Gemini client with plain-text mode.

## 4. Regional availability, privacy, cost

- Google Gemini availability, terms, rate limits and free-tier conditions vary
  by country/account and were not verified for any specific region; no
  prohibited location workaround is used.
- Only the operation's prompt and (for PDF generation) the selected PDF are sent
  directly to Google. No passwords, tokens, unrelated subjects, notes, history or
  keys are uploaded. Provider-side retention/terms were not independently
  verified; no stronger privacy claim is made.
- Quotas/costs depend on the student's Google account; there is no billing or
  quota-management platform. The default `gemini-3.8-flash` can be switched to
  `gemini-3.5-flash-lite` for lower cost.
- The release Android manifest receives `INTERNET` permission via
  `tool/configure_android.mjs`.

## 5. Actual API verification status

- **Code-level verification (performed in CI tests):** request construction
  (direct host, header-only key, UTF-8 Arabic prompt, PDF inline data, JSON
  schema, no temperature), key validation request, exact-model generation
  probe, response parsing (thought filtering, blocked/incomplete/empty/
  malformed), error classification (invalid key, permission/API disabled,
  model not found, quota, network, unsupported model), transient retry, JSON
  extraction and full validate → generate Arabic questions → parse → save flow
  against a mocked HTTP client and real test SQLite.
- **Live Gemini API verification was NOT performed:** no valid Gemini API key
  was available in this environment. An unauthenticated HTTPS probe of
  `https://generativelanguage.googleapis.com/v1beta/models` from the authoring
  Termux environment returned HTTP 403 `PERMISSION_DENIED`
  (`ACCESS_DENIED` on the service), so live authentication, model generation,
  Arabic generation, quotas and connectivity remain unverified in this
  environment. The student-facing checks in Settings let a user verify their
  own key and selected model directly.


## 6. Phases 3–6 Gemini API additions (checked 2026-12-31)

Official documentation checked:

- Generate content methods/response fields (`streamGenerateContent`,
  `GenerateContentResponse`, `finishReason`, `usageMetadata`):
  <https://ai.google.dev/api/generate-content>
- Streaming responses and SSE (`?alt=sse` REST example):
  <https://ai.google.dev/gemini-api/docs/text-generation#streaming-responses>
- Structured outputs (`responseMimeType: application/json` +
  `responseJsonSchema`): <https://ai.google.dev/gemini-api/docs/structured-output>
- Code execution tool: <https://ai.google.dev/gemini-api/docs/code-execution>

Fields used by the new pipeline:

- `POST /v1beta/models/{model}:streamGenerateContent?alt=sse` with the same
  `contents`/`generationConfig` body and `x-goog-api-key` header. SSE `data:`
  events are parsed incrementally; thought parts are ignored, blocked/incomplete
  finishes are surfaced, and final `usageMetadata` updates real token metrics.
- `generationConfig.responseMimeType = application/json` and
  `responseJsonSchema` for knowledge-map extraction, item-scoped generation and
  independent verification. The response schemas are passed in standard
  camelCase and match the existing `generateContent` integration.
- `generationConfig.thinkingConfig.thinkingLevel` (existing verified field) is
  passed as `LOW` for map/extraction/verifier and task-appropriate levels for
  generation.
- `inlineData` / `fileData` (existing verified fields) carry PDFs to the
  knowledge-map step; generation requests carry only assigned knowledge items.
- **Code execution is not enabled.** The official code-execution docs confirm
  the tool, but do not confirm that it can be combined with
  `responseJsonSchema`/structured output in this app's `generateContent`
  profile; the requirement says to use it only after confirming compatibility,
  so calculations verification remains an explicit limitation.
- HTTP 429 `Retry-After` is handled by the streaming orchestrator (drop to one
  parallel request, honor the header); no new Gemini API field is introduced
  for it. No API key is logged or included in error details.
