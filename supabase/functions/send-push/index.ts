// =============================================================================
// Hushfren — Supabase Edge Function: send-push (100% Native Web Crypto + fetch)
// Zero Node polyfills — works reliably on Supabase Deno Edge Runtime!
//
// Supports:
//   1. Database Webhook INSERT on `replies` (notifies post owner + @Anon mentions)
//   2. Database Webhook INSERT on `conversations` (notifies DM recipient)
//   3. Direct `{ type: "TEST", user_uid: "..." }` from the in-app "Test Push" button
//
// Required Edge Function Secrets:
//   - VAPID_PUBLIC_KEY
//   - VAPID_PRIVATE_KEY
//   - VAPID_SUBJECT (e.g. mailto:hello@hushfren.pages.dev)
// =============================================================================

import { createClient } from 'npm:@supabase/supabase-js@2';

interface PushSubRow {
  id: string;
  user_uid: string;
  anon_label: string;
  endpoint: string;
  p256dh: string;
  auth: string;
}

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const VAPID_PUBLIC_KEY = Deno.env.get('VAPID_PUBLIC_KEY') || '';
const VAPID_PRIVATE_KEY = Deno.env.get('VAPID_PRIVATE_KEY') || '';
const VAPID_SUBJECT =
  Deno.env.get('VAPID_SUBJECT') || 'mailto:hello@hushfren.pages.dev';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') || '';
const SUPABASE_SERVICE_ROLE_KEY =
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';

const encoder = new TextEncoder();

function base64UrlToBytes(str: string): Uint8Array {
  const pad = '='.repeat((4 - (str.length % 4)) % 4);
  const b64 = (str + pad).replace(/-/g, '+').replace(/_/g, '/');
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function bytesToBase64Url(bytes: Uint8Array): string {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function concatBytes(...arrays: Uint8Array[]): Uint8Array {
  const total = arrays.reduce((sum, a) => sum + a.length, 0);
  const out = new Uint8Array(total);
  let offset = 0;
  for (const a of arrays) {
    out.set(a, offset);
    offset += a.length;
  }
  return out;
}

async function hmacSha256(keyBytes: Uint8Array, data: Uint8Array): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey(
    'raw',
    keyBytes,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign']
  );
  const sig = await crypto.subtle.sign('HMAC', key, data);
  return new Uint8Array(sig);
}

async function hkdfExpand(
  salt: Uint8Array,
  ikm: Uint8Array,
  info: Uint8Array,
  length: number
): Promise<Uint8Array> {
  const prk = await hmacSha256(salt, ikm);
  const t1 = await hmacSha256(prk, concatBytes(info, new Uint8Array([1])));
  return t1.slice(0, length);
}

// RFC 8292 VAPID ES256 JWT
async function buildVapidAuthHeader(endpoint: string): Promise<string> {
  const origin = new URL(endpoint).origin;
  const pubBytes = base64UrlToBytes(VAPID_PUBLIC_KEY);
  if (pubBytes.length !== 65 || pubBytes[0] !== 4) {
    throw new Error('Invalid VAPID_PUBLIC_KEY format');
  }
  const x = bytesToBase64Url(pubBytes.slice(1, 33));
  const y = bytesToBase64Url(pubBytes.slice(33, 65));

  const privateKey = await crypto.subtle.importKey(
    'jwk',
    { kty: 'EC', crv: 'P-256', x, y, d: VAPID_PRIVATE_KEY },
    { name: 'ECDSA', namedCurve: 'P-256' },
    false,
    ['sign']
  );

  const headerB64 = bytesToBase64Url(
    encoder.encode(JSON.stringify({ typ: 'JWT', alg: 'ES256' }))
  );
  const exp = Math.floor(Date.now() / 1000) + 12 * 3600;
  const payloadB64 = bytesToBase64Url(
    encoder.encode(JSON.stringify({ aud: origin, exp, sub: VAPID_SUBJECT }))
  );
  const unsigned = `${headerB64}.${payloadB64}`;

  const rawSig = new Uint8Array(
    await crypto.subtle.sign(
      { name: 'ECDSA', hash: 'SHA-256' },
      privateKey,
      encoder.encode(unsigned)
    )
  );
  // WebCrypto ECDSA returns IEEE P1363 (64 bytes r||s) directly, which JWS ES256 requires
  const jwt = `${unsigned}.${bytesToBase64Url(rawSig)}`;
  return `vapid t=${jwt}, k=${VAPID_PUBLIC_KEY}`;
}

// RFC 8291 aes128gcm Web Push payload encryption
async function encryptWebPushPayload(
  plaintext: string,
  p256dhB64: string,
  authB64: string
): Promise<Uint8Array> {
  const uaPublicBytes = base64UrlToBytes(p256dhB64);
  const authSecret = base64UrlToBytes(authB64);

  const uaPublicKey = await crypto.subtle.importKey(
    'raw',
    uaPublicBytes,
    { name: 'ECDH', namedCurve: 'P-256' },
    true,
    []
  );

  const asKeyPair = await crypto.subtle.generateKey(
    { name: 'ECDH', namedCurve: 'P-256' },
    true,
    ['deriveBits']
  );

  const asPublicBytes = new Uint8Array(
    await crypto.subtle.exportKey('raw', asKeyPair.publicKey)
  );

  const sharedSecret = new Uint8Array(
    await crypto.subtle.deriveBits(
      { name: 'ECDH', public: uaPublicKey },
      asKeyPair.privateKey,
      256
    )
  );

  const salt = crypto.getRandomValues(new Uint8Array(16));

  // IKM = HKDF(salt=authSecret, ikm=sharedSecret, info="WebPush: info\0" || ua_public || as_public, 32)
  const keyInfo = concatBytes(
    encoder.encode('WebPush: info\0'),
    uaPublicBytes,
    asPublicBytes
  );
  const ikm = await hkdfExpand(authSecret, sharedSecret, keyInfo, 32);

  // CEK (16 bytes) & Nonce (12 bytes)
  const cek = await hkdfExpand(
    salt,
    ikm,
    encoder.encode('Content-Encoding: aes128gcm\0'),
    16
  );
  const nonce = await hkdfExpand(
    salt,
    ikm,
    encoder.encode('Content-Encoding: nonce\0'),
    12
  );

  const aesKey = await crypto.subtle.importKey(
    'raw',
    cek,
    { name: 'AES-GCM' },
    false,
    ['encrypt']
  );

  // Pad with 0x02 delimiter (final record)
  const recordPlaintext = concatBytes(encoder.encode(plaintext), new Uint8Array([2]));
  const ciphertext = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: 'AES-GCM', iv: nonce, tagLength: 128 },
      aesKey,
      recordPlaintext
    )
  );

  // aes128gcm header: salt (16) || rs (4, uint32 BE = 4096) || idlen (1 = 65) || keyid (65)
  const header = new Uint8Array(16 + 4 + 1 + asPublicBytes.length);
  header.set(salt, 0);
  new DataView(header.buffer).setUint32(16, 4096, false);
  header[20] = asPublicBytes.length;
  header.set(asPublicBytes, 21);

  return concatBytes(header, ciphertext);
}

async function sendWebPush(sub: PushSubRow, payloadJson: string): Promise<{ ok: boolean; status: number; error?: string }> {
  const encrypted = await encryptWebPushPayload(payloadJson, sub.p256dh, sub.auth);
  const authHeader = await buildVapidAuthHeader(sub.endpoint);

  const res = await fetch(sub.endpoint, {
    method: 'POST',
    headers: {
      Authorization: authHeader,
      'Content-Encoding': 'aes128gcm',
      'Content-Type': 'application/octet-stream',
      TTL: '86400',
      Urgency: 'high',
    },
    body: encrypted,
  });

  if (res.ok) {
    return { ok: true, status: res.status };
  }
  const text = await res.text().catch(() => '');
  return { ok: false, status: res.status, error: text.slice(0, 200) };
}

function extractMentionedAliases(text: string): string[] {
  const matches = text.match(/@(Anon #\d{2,4})\b/gi) || [];
  const unique = new Set<string>();
  for (const m of matches) {
    unique.add(m.replace(/^@/, '').replace(/^anon/i, 'Anon'));
  }
  return [...unique];
}

function truncate(text: string, maxLen = 110): string {
  const clean = text.replace(/\s+/g, ' ').trim();
  return clean.length > maxLen ? `${clean.slice(0, maxLen)}…` : clean;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { status: 200, headers: CORS_HEADERS });
  }

  if (!VAPID_PUBLIC_KEY || !VAPID_PRIVATE_KEY) {
    return new Response(
      JSON.stringify({ error: 'VAPID secrets not configured' }),
      { status: 500, headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' } }
    );
  }

  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    return new Response(
      JSON.stringify({ error: 'Supabase service credentials not configured' }),
      { status: 500, headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' } }
    );
  }

  try {
    const payload = await req.json();
    const type = String(payload.type || '');
    const table = String(payload.table || '');
    const record = (payload.record || {}) as Record<string, unknown>;

    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const errors: string[] = [];
    const targets = new Map<
      string,
      { sub: PushSubRow; title: string; body: string; url: string; tag: string }
    >();

    // Mode 0: Direct self-test push from the app's "Test Push" button
    if (type === 'TEST') {
      const targetUid = String(payload.user_uid || '');
      const targetEndpoint = String(payload.endpoint || '');
      if (targetUid || targetEndpoint) {
        let query = supabase.from('push_subscriptions').select('*');
        if (targetEndpoint) query = query.eq('endpoint', targetEndpoint);
        else query = query.eq('user_uid', targetUid);

        const { data: subs, error: subErr } = await query;
        if (subErr) errors.push(`DB push_subscriptions: ${subErr.message}`);
        for (const sub of (subs || []) as PushSubRow[]) {
          targets.set(sub.endpoint, {
            sub,
            title: 'Hushfren Push Aktif! 🔔',
            body: 'Notifikasi layar kunci berhasil terkirim dari server Supabase.',
            url: '/?tab=notif',
            tag: 'hushfren-test-push',
          });
        }
      }
    } else if (table === 'replies') {
      const postId = String(record.post_id || '');
      const replyAuthorUid = String(record.author_uid || '');
      const replyAlias = String(record.anon_label || 'Anon');
      const replyContent = String(record.content || '');

      if (postId) {
        const { data: post, error: postErr } = await supabase
          .from('posts')
          .select('id, author_uid, region, is_hidden')
          .eq('id', postId)
          .maybeSingle();
        if (postErr) errors.push(`DB posts: ${postErr.message}`);

        const isIdRegion = post?.region === 'id';

        if (post && !post.is_hidden && post.author_uid && post.author_uid !== replyAuthorUid) {
          const { data: ownerSubs, error: ownerErr } = await supabase
            .from('push_subscriptions')
            .select('*')
            .eq('user_uid', post.author_uid);
          if (ownerErr) errors.push(`DB ownerSubs: ${ownerErr.message}`);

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

        const mentionedAliases = extractMentionedAliases(replyContent);
        if (mentionedAliases.length > 0) {
          const { data: mentionSubs, error: mentionErr } = await supabase
            .from('push_subscriptions')
            .select('*')
            .in('anon_label', mentionedAliases);
          if (mentionErr) errors.push(`DB mentionSubs: ${mentionErr.message}`);

          for (const sub of (mentionSubs || []) as PushSubRow[]) {
            if (sub.user_uid === replyAuthorUid || targets.has(sub.endpoint)) continue;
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
      }
    } else if (table === 'conversations' && record.status === 'REQUEST') {
      const recipientUid = String(record.recipient_uid || '');
      const initiatorUid = String(record.initiator_uid || '');
      const initiatorAlias = String(record.initiator_alias || 'Anon');
      const preview = String(record.last_message_preview || '');

      if (recipientUid && recipientUid !== initiatorUid) {
        const { data: recipientSubs, error: recErr } = await supabase
          .from('push_subscriptions')
          .select('*')
          .eq('user_uid', recipientUid);
        if (recErr) errors.push(`DB recipientSubs: ${recErr.message}`);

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

    for (const item of targets.values()) {
      const pushPayload = JSON.stringify({
        title: item.title,
        body: item.body,
        url: item.url,
        tag: item.tag,
        icon: '/assets/icons/icon-192.png',
        badge: '/assets/icons/icon-192.png',
      });

      try {
        const result = await sendWebPush(item.sub, pushPayload);
        if (result.ok) {
          sentCount += 1;
        } else {
          console.error('[send-push] push endpoint error:', result.status, result.error);
          errors.push(`HTTP ${result.status}: ${result.error || 'Push rejected'}`);
          if (result.status === 404 || result.status === 410) {
            expiredEndpoints.push(item.sub.endpoint);
          }
        }
      } catch (err: unknown) {
        const msg = err instanceof Error ? err.message : String(err);
        console.error('[send-push] exception:', msg);
        errors.push(msg);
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
      { status: 200, headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' } }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
    });
  }
});
