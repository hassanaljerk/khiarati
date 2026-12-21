# Gemini AI integration, security and verification (2026-12-22)

## 1. Scope (PART 10 authority)

- **Gemini is the only implemented AI provider.** The former OpenAI-compatible
  option was removed; there is no OpenAI/Groq integration, no automatic provider
  switching and no multi-provider management UI.
- The lightweight `AiProviderKind`/`AiConfig`/`AiService` seam keeps the code
  modular for a future provider without building one today.
- Gemini is used for: PDF lecture → KQ2 question generation, a lightweight
  connection test, and optional "Explain with AI" answer explanations (shown in
  a sheet and never silently saved over stored content).

## 2. Model selection (checked against official documentation)

Source consulted on 2026-12-22: <https://ai.google.dev/gemini-api/docs/models>.
That page currently lists Gemini 4 (Carbon/Neon/Helium), Gemini 3.8/3.6/3.5
models and marks `gemini-2.5-flash` and `gemini-2.5-pro` as deprecated (requests
route to replacement models such as `gemini-3.5-flash-lite` / `gemini-3.8-flash`).

**Default model: `gemini-3.8-flash`.** Reasons:
- listed as **Stable** (production apps should use a specific stable model);
- Flash family balances speed/latency with multimodal capabilities needed for
  Arabic question generation, explanations and PDF document input;
- stronger quality than the Lite tier for Arabic educational content while
  cheaper/faster than the frontier Gemini 4 reasoning models.

Settings also offers documented alternatives (stored as the student's choice):
`gemini-3.5-flash-lite` (fastest/low-cost), `gemini-3.6-flash`,
`gemini-4-carbon`, `gemini-4-neon`, `gemini-helium`. The previously stored
`gemini-2.5-flash` value is transparently migrated to the new default. Structured
output uses `generationConfig.responseMimeType = application/json` for KQ2
generation (plain text mode omits it for explanations). The exact model code is
visible in Settings so a future deprecation can be changed without a release.

## 3. API key security

- Each device user enters their **own** key; it is stored in
  `flutter_secure_storage` (`AiSettingsRepository`, key name
  `khiarati.ai.api_key.gemini`), never in source, assets, Git, shared
  preferences, SQLite, logs, backups or error messages.
- Keys are sent only in the `x-goog-api-key` request header (never in URLs).
- Error details are sanitised and truncated; the key is never included in
  exceptions or UI.
- **Limitation:** secure storage raises the extraction bar but cannot make a
  client-held key impossible to extract from a device. It is the student's own
  key (not a shared app key embedded in the APK), which limits blast radius.

## 4. Backend proxy evaluation

- The repository has **no backend**, no Supabase integration and no existing
  server infrastructure. Creating a proxy would add a new hosted service,
  ongoing operational cost and a deployment region that must itself reach
  Gemini; it would also require authentication/abuse controls.
- Decision: **do not create a backend in this phase.** Continue with a
  per-student client key in secure storage and document the residual risk.
  Preferred future direction: a controlled backend proxy holding a shared
  provider key, with per-user authorization and quotas — only after explicit
  approval of hosting/costs and regional reachability.

## 5. Regional availability and connectivity

- Google Gemini availability, terms and free-tier conditions vary by country;
  no regional-restriction or Syria/compliance verification was performed, and
  no prohibited location workaround is used.
- A backend proxy would not automatically guarantee access from any region; the
  deployment region would have to be able to reach Gemini.
- Release Android manifest receives `INTERNET` permission via
  `tool/configure_android.mjs`; all calls are HTTPS.

## 6. Privacy, cost and reliability

- Only the operation's prompt and (for PDF generation) the selected PDF are sent
  to Gemini. No passwords, tokens, unrelated subjects, notes, history or keys
  are uploaded. Provider-side retention/terms were not independently verified;
  no stronger privacy claim is made.
- Quotas/costs depend on the student's Google account; no billing, payments or
  quota-management platform exists. The default model can be switched to a
  cheaper documented model in Settings. Request timeouts (90 s), network errors,
  invalid keys, quota/rate limits, server errors, empty/malformed responses and
  oversized PDFs (>20 MB) are handled with localized messages; failed
  generation keeps the form state so it can be retried safely.
- Generated KQ2 JSON is validated with the strict `ImportParser` (required
  fields, unique ids, options, exact correct answer, explanation) before the
  review screen; malformed output cannot enter the database.

## 7. Actual API verification status

- **Code-level verification only:** request builders (endpoint, header-only key,
  PDF inline data, plain-text vs JSON mode), response extraction, validation,
  key masking, prompt generation and configuration persistence are unit-tested.
- **Live API verification was not performed** in this environment: no Gemini
  credentials or authorised runtime region were available. An unauthenticated
  HTTPS probe of `https://generativelanguage.googleapis.com/v1beta/models` from
  the authoring Termux environment returned HTTP 403 `PERMISSION_DENIED`
  (`ACCESS_DENIED` on the service), so even basic service permission could not
  be confirmed from there. No claim is made that live authentication, Arabic
  generation, quotas or connectivity work; the Settings "Test connection"
  button lets a student verify their own key/model with a minimal request.
