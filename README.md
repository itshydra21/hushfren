<div align="center">

# Hushfren

**Real-time anonymous social timeline, alerts & safe 1-on-1 DM — zero-build single-file PWA powered by Supabase.**

[![Live App](https://img.shields.io/badge/Live-hushfren.com-0F766E?style=flat-square)](https://hushfren.com/)
[![About & FAQ](https://img.shields.io/badge/About-Tentang%20%26%20FAQ-0F766E?style=flat-square)](https://hushfren.com/tentang/)
[![Release](https://img.shields.io/badge/Release-v1.5.9-0F766E?style=flat-square)](https://github.com/itshydra21/hushfren/releases/tag/v1.5.9)
[![Instagram](https://img.shields.io/badge/Instagram-%40hushfren__anon-E4405F?style=flat-square&logo=instagram&logoColor=white)](https://www.instagram.com/hushfren_anon)
[![X](https://img.shields.io/badge/X-%40Hushfren-17171A?style=flat-square&logo=x&logoColor=white)](https://x.com/Hushfren)
[![Privacy & Rules](https://img.shields.io/badge/Policy-Privacy%20%26%20UGC%20Rules-17171A?style=flat-square)](https://hushfren.com/privacy/)
[![PWA Ready](https://img.shields.io/badge/PWA-Installable-0F766E?style=flat-square)](#-progressive-web-app-pwa)
[![Backend](https://img.shields.io/badge/Backend-Supabase%20Realtime-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](#-tech-stack)
[![Hosting](https://img.shields.io/badge/Hosted%20on-Cloudflare%20Pages-F38020?style=flat-square&logo=cloudflarepages&logoColor=white)](https://pages.cloudflare.com/)

<br />

<a href="https://hushfren.com">
  <img src="./assets/social/og-image.png" alt="Hushfren — Real-Time Anonymous Timeline & Safe 1-on-1 DM" width="760" />
</a>

</div>

---

**Hushfren** is a calm, warm editorial anonymous social web app built for honest thoughts, real-time reply threads, lock-screen Web Push alerts, and opt-in private conversations — with zero sign-up, zero build pipelines, and full mobile PWA support.

## ✨ Key Features

- **Dual Timelines & Bilingual UI (`🌐 | 🇮🇩`)**
  Switch seamlessly between the **Global** timeline (English) and **Indonesia** timeline (Bahasa Indonesia) right from the header — with automatic region detection for first-time visitors and smart language auto-routing in the composer. Topics adapt automatically:
  - Global: `All` · `Vent` · `Opinion` · `Work` · `Random`
  - Indonesia: `Semua` · `Curhat` · `Opini` · `Kerja` · `Random`
- **Two Card Styles**
  - **Texting** — clean, lightweight timeline text posts.
  - **Highlight Card** — soft pastel gradient quote cards set in *Newsreader* serif typography.
- **Real-Time Feed, Popular Ranking & Per-Comment `@Anon` Replies**
  - Live updates for new posts, likes (via RPC), post/comment deletions, and chronological reply threads through Supabase Realtime WebSockets.
  - Tap **Reply** on any comment to tag `@Anon #XXXX` directly (styled as mention pills) and notify that commenter automatically.
  - Choose your target timeline (**Global** or **Indonesia**) directly inside the composer before publishing, sort by **Latest** or **Popular** (`likes + replies`), and filter by topic chips.
- **Notifications Tab & Lock-Screen Web Push (`Feed | Alerts | DM`)**
  - In-app **Notifications** tab with real-time toasts, unread badge, catch-up sync for post replies & `@Anon` comment mentions, and tap-to-jump straight to the post thread.
  - Free **Lock-Screen Web Push (VAPID)** powered by a 100% native Web Crypto API (`aes128gcm` + `ES256`) Supabase Edge Function (`supabase/functions/send-push/index.ts`), `pg_net` database triggers (`supabase/sql/push_notifications.sql`), Service Worker push handlers (`sw.js`), and a built-in **Test Push** verification button.
- **Consistent Browser-Bound Anonymous Profile**
  - Automatic 4-digit anonymous alias (`Anon #1000–#9999`) with deterministic avatar colors backed by Supabase Anonymous Sign-Ins.
  - Persists reliably per browser via `localStorage`, a 1-year first-party cookie backup, and deterministic local fallback so participants stay recognizable across reloads, replies, and DMs without accounts.
- **Author-Only Post & Comment Deletion**
  - Authors see a **Delete** button (with confirmation modal) instead of *Report* on their own posts and comments, backed by server-side `delete_own_post` and `delete_own_reply` RPCs with instant real-time removal across all connected devices.
- **Safe Anonymous 1-on-1 DM**
  - Authors choose per-post whether to enable **Allow DM**.
  - Incoming messages arrive as **DM Requests** with explicit **Accept** (`ACTIVE`) or **Decline & Block** (`BLOCKED`) controls, plus an unread request badge in the bottom navigation bar and optional push alerts.
- **UGC Safety, Moderation & Policy Compliance**
  - Client + server-side validation: character limits (280 chars for posts/replies, 500 chars for DMs), anti-spam checks, keyword filtering, and server-side rate limiting.
  - First-time **Community Guidelines** acceptance gate before posting, replying, or sending DMs.
  - Structured **Report & Block** modal (5 violation reasons) for both posts and replies, instant local hiding, full cross-app user blocking (feed, replies & DMs), and unblock management inside **Privacy & Rules**.
  - Public bilingual **Privacy Policy & Community Guidelines** page at [`/privacy`](https://hushfren.com/privacy).
- **Installable Progressive Web App (PWA)**
  - Includes `pwa/manifest.webmanifest`, standard & Android adaptive maskable icons (`assets/icons/`), offline-resilient app-shell Service Worker (`sw.js`, never intercepting Supabase Realtime), and an in-app **Install App** prompt — ready for Home Screen install or Google Play TWA packaging.

---

## 🛠️ Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Frontend** | Standalone single-file `index.html` (Vanilla JS, semantic HTML, responsive CSS) |
| **PWA & Push Shell** | `pwa/manifest.webmanifest`, `sw.js` (App-Shell + Web Push VAPID), standard & maskable icons in `assets/icons/` |
| **Typography & Theme** | `Plus Jakarta Sans` + `Newsreader`, warm editorial paper (`#F6F4EF`) & deep pine-teal (`#0F766E`) |
| **Backend & Realtime** | [Supabase](https://supabase.com/) (PostgreSQL, Row-Level Security, Realtime WebSockets, RPC, `pg_net` triggers & Edge Functions) |
| **Web Push Delivery** | Native Web Crypto API (`aes128gcm` + `ES256`) on Supabase Deno Edge Runtime (zero external push SDKs) |
| **Authentication** | Supabase Anonymous Sign-Ins (zero PII) |
| **Hosting & Security** | Cloudflare Pages ([`hushfren.com`](https://hushfren.com)) + `_headers` (CSP, HSTS, SRI) |

---

## 📁 Project Structure

```text
hushfren/
├── admin/
│   └── index.html                       # Passkey-protected visual moderation & DAU/WAU/MAU dashboard (/admin)
├── assets/
│   ├── icons/                           # PWA & iOS icons (192px, 512px, maskable, apple-touch)
│   └── social/
│       └── og-image.png                 # Open Graph / X social link preview card (1200x630)
├── privacy/
│   └── index.html                       # Public bilingual Privacy Policy & UGC Guidelines (/privacy)
├── pwa/
│   └── manifest.webmanifest             # PWA manifest (standalone mode, scope "/", theme colors)
├── supabase/
│   ├── functions/send-push/index.ts     # Native Web Crypto VAPID Web Push Edge Function
│   └── sql/
│       ├── moderation_admin.sql         # Auto-moderation reports, dynamic blocklist & admin RPCs
│       └── push_notifications.sql       # push_subscriptions table, RLS, grants, RPCs & pg_net triggers
├── _headers                             # Cloudflare Pages HTTP security headers (required at root)
├── index.html                           # Complete standalone app entry point (required at root)
├── sw.js                                # Service Worker for "/" scope (required at root)
├── CHANGELOG.md                         # Version history and release notes
└── README.md                            # Project overview & documentation
```

---

## 🚀 Running Locally & Self-Hosting

No bundler or install step is required.

1. **Clone the repository:**
   ```bash
   git clone https://github.com/itshydra21/hushfren.git
   cd hushfren
   ```
2. **Serve locally** (recommended so PWA manifest & Service Worker paths resolve cleanly):
   ```bash
   npx serve .
   ```
3. *(Optional — Self-Hosting with Your Own Supabase Project)*
   - Update `window.HUSHFREN_CONFIG` at the top of `index.html` with your `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `VAPID_PUBLIC_KEY`.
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
   - **Enable Lock-Screen Web Push & Delete Own Comment:**
     1. Run [`supabase/sql/push_notifications.sql`](./supabase/sql/push_notifications.sql) in **Supabase → SQL Editor** (update the Edge Function URL in the trigger if using your own project ref).
     2. Deploy [`supabase/functions/send-push/index.ts`](./supabase/functions/send-push/index.ts) as a Supabase Edge Function named `send-push` with **Verify JWT** disabled (for `pg_net` webhooks & anonymous Test Push).
     3. Configure Edge Function Secrets: `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`, and `VAPID_SUBJECT` (e.g. `mailto:hello@yourdomain.com`).

---

## 📱 Progressive Web App (PWA)

- **Android (Chrome / Edge):** Open [`hushfren.com`](https://hushfren.com) and tap **Install App** in the footer (or browser menu `⋮ → Add to Home screen`).
- **iOS (Safari):** Tap **Share → Add to Home Screen** (Web Push on iOS requires installing to the Home Screen first).

---

## 📋 Changelog

See [`CHANGELOG.md`](./CHANGELOG.md) or [GitHub Releases](https://github.com/itshydra21/hushfren/releases) for the complete version history.

---

## 🛡️ Security & Privacy Notes

- Hushfren never asks for names, emails, phone numbers, or passwords.
- All traffic is encrypted in transit via HTTPS/TLS, and 1-on-1 DMs are isolated by Supabase Row-Level Security (RLS) rather than end-to-end encryption.
- Push notification keys are never stored with personal data — only anonymous device endpoints scoped to the browser session.
- Found abusive content or a bug? Use the in-app **Report & Block** controls or open an issue on [GitHub Issues](https://github.com/itshydra21/hushfren/issues).