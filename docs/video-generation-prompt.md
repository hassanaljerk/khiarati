# Khiarati — video generation prompt + recording request

Two deliverables:

1. **A ready prompt** to paste into an AI video tool (Sora, Veo, Kling,
   Runway, Pika…) to generate the tutorial/marketing clip.
2. **The exact recordings and assets** to send so the clip can be assembled
   with the real app on screen.

> Important: AI video generators cannot reproduce a real app UI faithfully
> (text turns to gibberish and buttons move). Use the AI prompt for the
> **intro, outro and b-roll**; use **real screen recordings** for the parts
> that teach the app. The scene numbers below are shared by both, so the AI
> clips and your recordings drop into the same timeline.

---

## 1. The AI video prompt (English — best support)

Paste this whole block into the video tool:

```
Create a 75-second vertical video (9:16, 1080x1920, 60 fps) — a calm,
premium explainer for an Android study app named "Khiarati" (Arabic: خياراتي).

BRAND
- Primary colour: teal #0F766E. Surfaces: soft mint-tinted white #F4FAF9.
- Accent: cyan #0E7490. Success: green #15803D. Error: red #B91C1C.
- Rounded corners (24 px), soft shadows, generous spacing, custom flat
  non-Material-3 design with floating capsule navigation.
- Arabic UI, right-to-left. IBM Plex Sans Arabic typeface, bold headings.
  Subtle animated gradient background, no clutter.

STORY BEATS (keep the phone centred; text animates in cleanly)
1) 0:00–0:06  App icon scales in, wordmark "خياراتي" writes itself.
2) 0:06–0:16  A stylised Android phone shows a dashboard: a circular progress
   ring at the top and four rounded cards. On each card an icon sits on the
   right with a large bold Arabic label beside it, and a big number below
   (labels: إجمالي الأسئلة، البنوك، الأسئلة المتقنة، المتبقية). Numbers count up.
3) 0:16–0:28  A "flashcards" motif: four answer options slide in, the correct
   one glows teal and gets a check, an explanation card unfolds beneath it.
4) 0:28–0:42  A simple bar chart grows: النشاط الأسبوعي، with small teal and
   green bars and a label "إحصائيات".
5) 0:42–0:58  A shield/lock with a check mark, caption "يعمل دون إنترنت" and
   "بياناتك على جهازك". A small JSON/paper icon flies into the phone.
6) 0:58–1:15  Phone turns, four feature chips light up one by one:
   "مراجعة ذكية" · "وضع الأخطاء" · "مجموعات دراسية" · "نسخة احتياطية".
   End on the icon, wordmark and the line "ادرس بذكاء".

MOTION & AUDIO
- Smooth easing, soft parallax, no camera shake, no lens flares.
- Minimal upbeat background music (no vocals), gentle whoosh on transitions.
- Leave a clean lower-third area free for Arabic captions.
- Do NOT invent readable interface text beyond the exact Arabic strings above.

NEGATIVE: no English UI, no human faces, no brand logos, no watermark, no
glitch effects, no fast cuts, no duplicated/invented text.
```

Tip: if the tool accepts a **reference image**, feed it a screenshot of the
app so the palette and card shapes match.

### Arabic version of the prompt

```
أنشئ فيديو تعريفيًا عموديًا (9:16، دقة 1080×1920، 60 إطارًا/ث) مدته 75 ثانية
لتطبيق دراسة أندرويد اسمه «خياراتي».
الهوية: الأخضر المزرق #0F766E، خلفيات نعناعية فاتحة، لمسة سماوية #0E7490،
زوايا دائرية 24، ظلال ناعمة، واجهة عربية من اليمين لليسار بخط عربي دائري عريض.
المشاهد: (1) ظهور الأيقونة وكلمة «خياراتي». (2) هاتف يعرض لوحة رئيسية فيها حلقة
تقدّم وأربع بطاقات، في كل بطاقة أيقونة وبجانبها اسم كبير بخط عريض وتحتها رقم
كبير: إجمالي الأسئلة، البنوك، الأسئلة المتقنة، المتبقية. (3) أربعة خيارات
إجابة تتضح فتُضاء الإجابة الصحيحة ويظهر الشرح. (4) مخطط أعمدة «النشاط
الأسبوعي». (5) درع وقفل مع عبارة «يعمل دون إنترنت» و«بياناتك على جهازك».
(6) أربع ميزات: مراجعة ذكية، وضع الأخطاء، مجموعات دراسية، نسخة احتياطية،
ثم ختام «ادرس بذكاء». حركة ناعمة وموسيقى هادئة بلا غناء، ولا تكتب أي نص غير
المذكور، بلا وجوه أو شعارات أو علامات مائية.
```

## 2. Voice-over prompt (for an AI TTS voice)

```
Read the following as a warm, confident Modern Standard Arabic narrator, slow
and clear, with short pauses between sentences. Male or female, neutral Gulf
accent, no background music.

خياراتي تطبيق مجاني للدراسة يعمل بالكامل على جهازك دون إنترنت.
حوّل ملزمتك إلى بنك أسئلة بمساعدة أي أداة ذكاء اصطناعي.
انسخ البرومت من الإعدادات، الصقه مع ملفك، ثم استورد ملف الأسئلة في التطبيق.
راجع بالمراجعة الذكية، وتابع تقدّمك في الإحصائيات، ونظّم أسئلتك في مجموعات.
بياناتك تبقى عندك، بلا حساب وبلا سيرفر.
```

## 3. Recordings and assets I need from you

Send these so the real app steps can be edited into the video. Keep everything
**1080×1920 portrait**, 30–60 fps, Do Not Disturb on, notifications hidden.

| # | What to record | Length | Notes |
|---|----------------|--------|-------|
| R1 | Cold open of the app (splash → home dashboard) | 15 s | Let the counters finish counting up. |
| R2 | Settings → Tools → **Question generation prompt** → pick **No explanations** → tap **Copy prompt** | 20 s | Show the confirmation snackbar. |
| R3 | Same screen with **With explanations** selected | 8 s | To show the two variants. |
| R4 | Paste the prompt into your AI tool with the PDF attached, then the returned JSON being copied | 25 s | Blur any personal data; a mock-up is fine. |
| R5 | Home → **Import questions** → paste → **Validate** → preview → **Import** | 30 s | Show the success state and the new bank. |
| R6 | Open the bank → **Smart Retry** → answer one question correctly | 20 s | Show the green feedback. |
| R7 | Answer one question incorrectly and show the explanation | 20 s | Only in the *with explanations* build. |
| R8 | Results screen after a session | 10 s | Accuracy, mastered, still learning. |
| R9 | Statistics screen, slow scroll | 20 s | Counters, weekly chart, per-bank rows. |
| R10 | Study groups: create a group (colour + icon), pick questions, study it | 30 s | |
| R11 | Settings: theme light ↔ dark, language AR ↔ EN, mastery slider, **Back up data** | 25 s | |
| A1 | The exact JSON you imported | file | So captions can name the bank correctly. |
| A2 | App icon PNG (512×512) and wordmark | files | From `assets/branding/`. |
| A3 | Your preferred narration take (optional) | audio | If not, I use the TTS prompt above. |
| A4 | Any logo/watermark and the download link to show in the outro | text | |

### How to capture on Android

- Built-in: **Settings → System → Screen recording** (Pixel) or the
  manufacturer's recorder; choose microphone **off** for raw clips.
- Or install **AZ Screen Recorder** / **XRecorder** and record at 1080p.
- For clean taps, enable **Show taps** in Developer options.
- Record each row as a **separate clip** and name it `R1.mp4` … `R11.mp4`.

### What I can then do

- If `ffmpeg` is installed in Termux (`pkg install ffmpeg`), I can trim,
  concatenate, add captions and the voice-over, and export the final MP4.
- Otherwise I can provide the exact edit list, the caption file
  (`captions.ar.srt`, `captions.en.srt`) and the music/beat sheet so any
  editor (CapCut, Kdenlive, Premiere) can finish it in minutes.
