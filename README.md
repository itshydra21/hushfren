<div align="center">

# Hushfren

**Real-time anonymous social timeline & safe 1-on-1 DM — zero-build single-file PWA powered by Supabase.**

[![Live App](https://img.shields.io/badge/Live-hushfren.pages.dev-0F766E?style=flat-square)](https://hushfren.pages.dev)
[![Privacy & Rules](https://img.shields.io/badge/Policy-Privacy%20%26%20UGC%20Rules-17171A?style=flat-square)](https://hushfren.pages.dev/privacy.html)
[![PWA Ready](https://img.shields.io/badge/PWA-Installable-0F766E?style=flat-square)](#-progressive-web-app-pwa)
[![Backend](https://img.shields.io/badge/Backend-Supabase%20Realtime-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](#-tech-stack)
[![Hosting](https://img.shields.io/badge/Hosted%20on-Cloudflare%20Pages-F38020?style=flat-square&logo=cloudflarepages&logoColor=white)](https://pages.cloudflare.com/)

<br />

<a href="https://hushfren.pages.dev">
  <img src="./og-image.png" alt="Hushfren — Real-Time Anonymous Timeline & Safe 1-on-1 DM" width="760" />
</a>

</div>

---

**Hushfren** is a calm, warm editorial anonymous social web app built for honest thoughts, real-time reply threads, and opt-in private conversations — with zero sign-up, zero build pipelines, and full mobile PWA support.

## ✨ Key Features

- **Dual Timelines & Bilingual UI (`🌐 | 🇮🇩`)**
  Switch seamlessly between the **Global** timeline (default, English) and **Indonesia** timeline (Bahasa Indonesia) right from the header. Topics adapt automatically:
  - Global: `All` · `Vent` · `Opinion` · `Work` · `Random`
  - Indonesia: `Semua` · `Curhat` · `Opini` · `Kerja` · `Random`
- **Two Card Styles**
  - **Texting** — clean, lightweight timeline text posts.
  - **Highlight Card** — soft pastel gradient quote cards set in *Newsreader* serif typography.
- **Real-Time Feed, Popular Ranking & Per-Comment `@Anon` Replies**
  - Live updates for new posts, likes (via RPC), post deletions, and chronological reply threads through Supabase Realtime WebSockets.
  - Tap **Reply** on any comment to tag `@Anon #XXXX` directly (styled as mention pills) and notify that commenter automatically.
  - Choose your target timeline (**Global** or **Indonesia**) directly inside the composer before publishing, sort by **Latest** or **Popular** (`likes + replies`), and filter by topic chips.
- **Notifications Tab & Optional Lock-Screen Web Push (`Feed | Alerts | DM`)**
  - In-app **Notifications** tab with real-time toasts, unread badge, catch-up sync for post replies & `@Anon` comment mentions, and tap-to-jump straight to the post thread.
  - Optional free **Web Push (VAPID)** support via Service Worker (`sw.js`), `supabase/push_notifications.sql`, and `supabase/functions/send-push/index.ts`.
- **Consistent Browser-Bound Anonymous Profile**
  - Automatic 4-digit anonymous alias (`Anon #1000–#9999`) with deterministic avatar colors backed by Supabase Anonymous Sign-Ins.
  - Persists reliably per browser via `localStorage`, a 1-year first-party cookie backup, and deterministic local fallback so participants stay recognizable across reloads, replies, and DMs without accounts.
- **Own-Post Deletion**
  - Post authors see a **Delete** button (with confirmation modal) instead of *Report* on their own posts, backed by the server-side `delete_own_post` RPC with instant real-time removal across all connected devices.
- **Safe Anonymous 1-on-1 DM**
  - Authors choose per-post whether to enable **Allow DM**.
  - Incoming messages arrive as **DM Requests** with explicit **Accept** (`ACTIVE`) or **Decline & Block** (`BLOCKED`) controls, plus an unread request badge in the bottom navigation bar.
- **UGC Safety, Moderation & Policy Compliance**
  - Client + server-side validation: character limits (280 chars for posts/replies, 500 chars for DMs), anti-spam checks, keyword filtering, and server-side rate limiting.
  - First-time **Community Guidelines** acceptance gate before posting, replying, or sending DMs.
  - Structured **Report & Block** modal (5 violation reasons) for both posts and replies, instant local hiding, full cross-app user blocking (feed, replies & DMs), and unblock management inside **Privacy & Rules**.
  - Public bilingual **Privacy Policy & Community Guidelines** page at [`/privacy.html`](https://hushfren.pages.dev/privacy.html).
- **Installable Progressive Web App (PWA)**
  - Includes `manifest.webmanifest`, standard & Android adaptive maskable icons, offline-resilient app-shell Service Worker (`sw.js`, never intercepting Supabase Realtime), and an in-app **Install App** prompt — ready for Home Screen install or Google Play TWA packaging.

---

## 🛠️ Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Frontend** | Standalone single-file `index.html` (Vanilla JS, semantic HTML, responsive CSS) |
| **PWA & Push Shell** | `manifest.webmanifest`, `sw.js` (App-Shell + Web Push VAPID), standard & maskable PNG icons |
| **Typography & Theme** | `Plus Jakarta Sans` + `Newsreader`, warm editorial paper (`#F6F4EF`) & deep pine-teal (`#0F766E`) |
| **Backend & Realtime** | [Supabase](https://supabase.com/) (PostgreSQL, Row-Level Security, Realtime WebSockets, RPC, Edge Functions & triggers) |
| **Authentication** | Supabase Anonymous Sign-Ins (zero PII) |
| **Hosting** | Cloudflare Pages ([`hushfren.pages.dev`](https://hushfren.pages.dev)) |

---

## 📁 Project Structure

```text
hushfren/
├── index.html                           # Complete standalone application (markup, styles, i18n, Supabase client & UI)
├── privacy.html                         # Public bilingual Privacy Policy & UGC Community Guidelines
├── manifest.webmanifest                 # PWA manifest (standalone mode, icons, theme colors)
├── sw.js                                # Service Worker (app-shell caching + Web Push handlers)
├── supabase/
│   ├── push_notifications.sql           # SQL table & RLS policies for push_subscriptions
│   └── functions/send-push/index.ts     # Supabase Edge Function for free VAPID Web Push alerts
├── icon-192.png                         # PWA icon (192x192)
├── icon-512.png                         # PWA icon (512x512)
├── icon-512-maskable.png                # Android adaptive maskable icon (512x512)
├── apple-touch-icon.png                 # iOS Home Screen icon (1024x1024)
├── og-image.png                         # Open Graph / X social link preview card (1200x630)
└── README.md                            # Project overview & documentation
```

---

## 🚀 Running Locally

No bundler or install step is required.

1. Clone the repository:
   ```bash
   git clone https://github.com/itshydra21/hushfren.git
   cd hushfren
   ```
2. Serve locally (recommended so PWA manifest & Service Worker paths resolve cleanly):
   ```bash
   npx serve .
   ```
3. *(Optional — Self-Hosting with Your Own Supabase Project)*
   - Update `window.HUSHFREN_CONFIG` at the top of `index.html` with your `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
   - Enable **Anonymous Sign-Ins** in Supabase Dashboard (`Authentication → Providers → Anonymous Sign-Ins`).
   - Provision the `posts`, `replies`, `conversations`, and `messages` tables with RLS policies, Realtime publication, `increment_post_like(target_post_id uuid)`, and the owner-scoped post deletion RPC:
     ```sql
     create or replace function public.delete_own_post(target_post_id uuid)
     returns boolean
     language plpgsql
     security definer
     set search_path = public
     as $$
     declare
       affected integer;
     begin
       if auth.uid() is null then
         raise exception 'Unauthorized';
       end if;

       update public.posts
       set is_hidden = true
       where id = target_post_id
         and author_uid = auth.uid()
         and is_hidden = false;

       get diagnostics affected = row_count;
       return affected > 0;
     end;
     $$;

     grant execute on function public.delete_own_post(uuid) to authenticated;
     ```

---

## 📱 Progressive Web App (PWA)

- **Android (Chrome / Edge):** Open [`hushfren.pages.dev`](https://hushfren.pages.dev) and tap **Install App** in the footer (or browser menu `⋮ → Add to Home screen`).
- **iOS (Safari):** Tap **Share → Add to Home Screen**.

---

## 🛡️ Security & Privacy Notes

- Hushfren never asks for names, emails, phone numbers, or passwords.
- All traffic is encrypted in transit via HTTPS/TLS, and 1-on-1 DMs are isolated by Supabase Row-Level Security (RLS) rather than end-to-end encryption.
- Found abusive content or a bug? Use the in-app **Report & Block** controls or open an issue on [GitHub Issues](https://github.com/itshydra21/hushfren/issues).