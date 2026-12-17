// =============================================================================
// Hushfren — Supabase Edge Function: send-push
// Sends free Web Push (VAPID) notifications when:
//   1. Someone replies to a user's post (table: replies, event: INSERT)
//   2. Someone mentions @Anon #XXXX inside a comment (table: replies, event: INSERT)
//   3. Someone sends a new DM Request (table: conversations, event: INSERT)
//
// Required Edge Function Secrets (Supabase Dashboard -> Edge Functions -> Secrets):
//   - VAPID_PUBLIC_KEY
//   - VAPID_PRIVATE_KEY
//   - VAPID_SUBJECT (e.g. mailto:admin@hushfren.pages.dev)
//   (SUPABASE_URL & SUPABASE_SERVICE_ROLE_KEY are automatically provided by Supabase)
// =============================================================================

import { createClient } from 'npm:@supabase/supabase-js@2';
import webpush from 'npm:web-push@3.6.7';

interface WebhookPayload {
  type?: string;
  table?: string;
  schema?: string;
  record?: Record<string, unknown>;
}

interface PushSubRow {
  id: string;
  user_uid: string;
  anon_label: string;
  endpoint: string;
  p256dh: string;
  auth: string;
}

const VAPID_PUBLIC_KEY = Deno.env.get('VAPID_PUBLIC_KEY') || '';
const VAPID_PRIVATE_KEY = Deno.env.get('VAPID_PRIVATE_KEY') || '';
const VAPID_SUBJECT =
  Deno.env.get('VAPID_SUBJECT') || 'mailto:hello@hushfren.pages.dev';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') || '';
const SUPABASE_SERVICE_ROLE_KEY =
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';

if (VAPID_PUBLIC_KEY && VAPID_PRIVATE_KEY) {
  webpush.setVapidDetails(VAPID_SUBJECT, VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY);
}

function extractMentionedAliases(text: string): string[] {
  const matches = text.match(/@(Anon #\d{2,4})\b/gi) || [];
  const unique = new Set<string>();
  for (const m of matches) {
    const clean = m.replace(/^@/, '').replace(/^anon/i, 'Anon');
    unique.add(clean);
  }
  return [...unique];
}

function truncate(text: string, maxLen = 110): string {
  const clean = text.replace(/\s+/g, ' ').trim();
  return clean.length > maxLen ? `${clean.slice(0, maxLen)}…` : clean;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { status: 200 });
  }

  if (!VAPID_PUBLIC_KEY || !VAPID_PRIVATE_KEY) {
    return new Response(
      JSON.stringify({ error: 'VAPID secrets not configured' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    );
  }

  try {
    const payload = (await req.json()) as WebhookPayload;
    const table = payload.table || '';
    const record = payload.record || {};

    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

    // Map<endpoint, { sub, title, body, url, tag }>
    const targets = new Map<
      string,
      { sub: PushSubRow; title: string; body: string; url: string; tag: string }
    >();

    if (table === 'replies') {
      const postId = String(record.post_id || '');
      const replyAuthorUid = String(record.author_uid || '');
      const replyAlias = String(record.anon_label || 'Anon');
      const replyContent = String(record.content || '');

      if (!postId) {
        return new Response(JSON.stringify({ sent: 0 }), {
          headers: { 'Content-Type': 'application/json' },
        });
      }

      // 1. Notify post owner (if different from reply author)
      const { data: post } = await supabase
        .from('posts')
        .select('id, author_uid, region, is_hidden')
        .eq('id', postId)
        .maybeSingle();

      const isIdRegion = post?.region === 'id';

      if (post && !post.is_hidden && post.author_uid && post.author_uid !== replyAuthorUid) {
        const { data: ownerSubs } = await supabase
          .from('push_subscriptions')
          .select('*')
          .eq('user_uid', post.author_uid);

        for (const sub of (ownerSubs || []) as PushSubRow[]) {
          targets.set(sub.endpoint, {
            sub,
            title: isIdRegion
              ? `${replyAlias} membalas postinganmu`
              : `${replyAlias} replied to your post`,
            body: truncate(replyContent),
            url: `/?post=${encodeURIComponent(postId)}`,
            tag: `hushfren-reply-${postId}`,
          });
        }
      }

      // 2. Notify users explicitly tagged via @Anon #XXXX in the reply
      const mentionedAliases = extractMentionedAliases(replyContent);
      if (mentionedAliases.length > 0) {
        const { data: mentionSubs } = await supabase
          .from('push_subscriptions')
          .select('*')
          .in('anon_label', mentionedAliases);

        for (const sub of (mentionSubs || []) as PushSubRow[]) {
          if (sub.user_uid === replyAuthorUid) continue;
          if (targets.has(sub.endpoint)) continue; // already notified as post owner
          targets.set(sub.endpoint, {
            sub,
            title: isIdRegion
              ? `${replyAlias} membalas komentarmu`
              : `${replyAlias} replied to your comment`,
            body: truncate(replyContent),
            url: `/?post=${encodeURIComponent(postId)}`,
            tag: `hushfren-mention-${postId}`,
          });
        }
      }
    } else if (table === 'conversations' && record.status === 'REQUEST') {
      const recipientUid = String(record.recipient_uid || '');
      const initiatorUid = String(record.initiator_uid || '');
      const initiatorAlias = String(record.initiator_alias || 'Anon');
      const preview = String(record.last_message_preview || '');

      if (recipientUid && recipientUid !== initiatorUid) {
        const { data: recipientSubs } = await supabase
          .from('push_subscriptions')
          .select('*')
          .eq('user_uid', recipientUid);

        for (const sub of (recipientSubs || []) as PushSubRow[]) {
          targets.set(sub.endpoint, {
            sub,
            title: `New DM Request from ${initiatorAlias}`,
            body: truncate(preview || 'Open Hushfren to accept or decline.'),
            url: '/?tab=dm',
            tag: `hushfren-dm-${String(record.id || '')}`,
          });
        }
      }
    }

    let sentCount = 0;
    const expiredEndpoints: string[] = [];
    const errors: string[] = [];

    for (const item of targets.values()) {
      const pushPayload = JSON.stringify({
        title: item.title,
        body: item.body,
        url: item.url,
        tag: item.tag,
        icon: '/icon-192.png',
        badge: '/icon-192.png',
      });

      try {
        await webpush.sendNotification(
          {
            endpoint: item.sub.endpoint,
            keys: {
              p256dh: item.sub.p256dh,
              auth: item.sub.auth,
            },
          },
          pushPayload
        );
        sentCount += 1;
      } catch (err: unknown) {
        const statusCode =
          typeof err === 'object' && err !== null && 'statusCode' in err
            ? Number((err as { statusCode?: number }).statusCode)
            : 0;
        const msg = err instanceof Error ? err.message : String(err);
        console.error('[send-push] delivery failed:', statusCode, msg);
        errors.push(`${statusCode || 'ERR'}: ${msg}`);
        if (statusCode === 404 || statusCode === 410) {
          expiredEndpoints.push(item.sub.endpoint);
        }
      }
    }

    if (expiredEndpoints.length > 0) {
      await supabase
        .from('push_subscriptions')
        .delete()
        .in('endpoint', expiredEndpoints);
    }

    return new Response(
      JSON.stringify({
        matched: targets.size,
        sent: sentCount,
        cleaned: expiredEndpoints.length,
        errors,
      }),
      { status: 200, headers: { 'Content-Type': 'application/json' } }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  }
});
