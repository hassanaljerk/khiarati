# Khiarati — tutorial video script (سكربت الفيديو التعليمي)

A ready-to-record plan for a screen-capture tutorial. Two cuts are described:
a **short cut** (~90 seconds) for social posts and a **full cut** (~5 minutes)
for a complete walkthrough. All narration is written in Arabic (MSA, neutral).

> The actual recording and rendering happen on a phone/PC with a screen
> recorder (AZ Recorder, XRecorder, scrcpy, OBS…). This file is the shot list,
> the on-screen text and the voice-over so the video can be produced in one
> take.

## Recording checklist

- Resolution **1080×1920** (portrait), 30 or 60 fps.
- Enable **Do Not Disturb**, hide notifications and the status bar if possible.
- Set the app to **English** for the short cut and to **Arabic** for the full
  cut (or record both and label them).
- Prepare one small PDF (2–3 pages) and its AI-generated
  `KHIARATI_MCQ_V1` JSON **before** recording, so no waiting is shown.
- Do a silent practice run once; then record the voice-over separately and lay
  it over the capture.
- Keep taps deliberate: pause ~0.5 s after each tap so the viewer can follow.

## Scene list — full cut (~5 min)

| # | Time | On screen | Voice-over (Arabic) |
|---|------|-----------|---------------------|
| 1 | 0:00–0:15 | Icon on the home screen, then the app splash. | «خياراتي تطبيق مجاني للدراسة وحفظ المعلومات، يعمل بالكامل على جهازك دون إنترنت، وبالعربية والإنجليزية.» |
| 2 | 0:15–0:40 | Welcome tour: swipe through the pages, then **Skip/ابدأ**. | «عند أول تشغيل تظهر جولة تعريفية قصيرة. يمكنك تخطيها والبدء مباشرة.» |
| 3 | 0:40–1:00 | Home dashboard: overall progress card and the four counters. | «هذه الشاشة الرئيسية: نسبة التقدّم العام، وعدد الأسئلة، والبنوك، والأسئلة المتقنة والمتبقية.» |
| 4 | 1:00–1:40 | **Settings → Tools → Question generation prompt**. Show the two options, pick **No explanations**, tap **Copy prompt**. | «من الإعدادات ثم أدوات نفتح برومت توليد الأسئلة. اختر بدون شرح للحصول على ملف أصغر، أو مع الشرح ليشرح لك سبب الإجابة. ثم انسخ البرومت.» |
| 5 | 1:40–2:20 | Paste the prompt into an AI assistant, attach the PDF, show the returned JSON, copy it. (Can be a screen-recording or a mock-up.) | «الصق البرومت في أي أداة ذكاء اصطناعي، وأرفق ملفك PDF. ستُنتج لك ملف JSON جاهزًا للاستيراد. انسخه.» |
| 6 | 2:20–2:50 | Home → **Import questions**. Paste, show validation summary, preview, then **Import**. | «ارجع للتطبيق، استيراد أسئلة، الصق JSON، وبعد التحقق والمعاينة اضغط استيراد. سيصبح البنك جاهزًا فورًا.» |
| 7 | 2:50–3:20 | Banks screen → open the bank → **Smart Retry**. Answer two questions, show feedback and the explanation. | «افتح البنك وابدأ المراجعة الذكية. الأسئلة الخاطئة تُعاد عليك أولًا، وكل إجابة تُحفظ في سجلّك.» |
| 8 | 3:20–3:45 | Post-session results: accuracy, mastered, still learning. | «في نهاية الجلسة ترى دقتك وعدد ما أتقنته وما زال قيد التعلّم.» |
| 9 | 3:45–4:15 | Statistics screen: counters, weekly activity, per-bank progress, most-wrong questions. | «شاشة الإحصائيات تجمع لك كل الأرقام: نشاط الأسبوع، تقدّم كل بنك، وأكثر الأسئلة التي تخطئ فيها.» |
| 10 | 4:15–4:40 | Study groups: create a group, colour + icon, pick questions, study the group. | «يمكنك تنظيم أسئلتك في مجموعات دراسية بلون وأيقونة، ودراسة المجموعة وحدها.» |
| 11 | 4:40–5:00 | Settings: theme light/dark, language, mastery threshold, **Back up data**. | «من الإعدادات غيّر السمة أو اللغة، واضبط حد الإتقان، وخُذ نسخة احتياطية قبل تغيير الجهاز.» |

## Scene list — short cut (~90 s)

1. **0:00–0:10** Splash + counters on Home.
2. **0:10–0:30** Settings → Tools → prompt → **Copy**.
3. **0:30–0:50** AI assistant returns the JSON (fast-forward), then Import →
   **Import**.
4. **0:50–1:10** Smart Retry: one right answer, one wrong answer with feedback.
5. **1:10–1:30** Statistics + closing line: «كل شيء يعمل دون إنترنت، وبياناتك
   تبقى على جهازك.»

## On-screen text (lower thirds)

- «يعمل بالكامل دون إنترنت» — Offline by design.
- «اقرأ البرومت وانسخه» — Copy the built-in prompt.
- «الصق الملف واستورد» — Paste the JSON and import.
- «مراجعة ذكية تتذكّر إجاباتك» — Spaced, mastery-based review.
- «نسخة احتياطية بضغطة» — One-tap backup.

## Voice-over — clean script (Arabic)

> خياراتي تطبيق مجاني للدراسة يعمل بالكامل على جهازك دون إنترنت.
> حوّل ملزمتك إلى بنك أسئلة بمساعدة أي أداة ذكاء اصطناعي: افتح الإعدادات ثم
> أدوات، وانسخ برومت توليد الأسئلة، بدون شرح أو مع الشرح.
> الصق البرومت في الأداة مع ملفك، ثم استورد ملف JSON الناتج في شاشة استيراد
> الأسئلة.
> بعد ذلك راجع ب نظم ذكية: المراجعة الذكية، مراجعة الأخطاء، أو كل الأسئلة، مع
> شرح ورجوع لكل خطأ.
> تابع تقدّمك في الإحصائيات، ونظّم أسئلتك في مجموعات دراسية، وخُذ نسخة احتياطية
> في أي وقت. بياناتك تبقى عندك، بلا حساب وبلا سيرفر.

## Publishing notes

- Suggested title: «خياراتي — حوّل ملزمتك إلى بنك أسئلة وادرسها بذكاء».
- Add Arabic and English subtitles; keep the JSON content out of frame or blur
  personal data.
- Put the download link (GitHub release `vX.Y.Z`) in the description and pin a
  comment with the **universal APK** for the easiest install.
- Chapters (YouTube): مقدمة · توليد الأسئلة · الاستيراد · الدراسة · الإحصائيات
  · المجموعات · الإعدادات · الخاتمة.
