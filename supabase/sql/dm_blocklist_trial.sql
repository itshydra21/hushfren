-- =============================================================================
-- Hushfren — Filter Kata Kunci Otomatis untuk DM (Mode Trial: Bisa Pause/Revoke)
-- Jalankan 1x di Supabase Dashboard -> SQL Editor -> New query -> Run
--
-- Aman dijalankan kapan saja (idempotent): tidak mengubah sandi admin,
-- threshold laporan, maupun daftar kata terlarang yang sudah ada.
-- =============================================================================

-- 1. Tambah sakelar on/off khusus DM di tabel moderation_config (default: aktif)
alter table public.moderation_config
  add column if not exists dm_blocklist_enabled boolean not null default true;

-- 2. Helper bersama untuk mengecek isi DM terhadap daftar kata terlarang di HQ
create or replace function public.assert_dm_blocklist_clean(p_text text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_enabled boolean := false;
  kw text;
  kw_list text[];
  haystack text;
begin
  select coalesce(dm_blocklist_enabled, false), blocked_keywords
  into v_enabled, kw_list
  from public.moderation_config
  where id = 1;

  -- Jika sedang dijeda (pause) dari Hushfren HQ, langsung loloskan
  if not coalesce(v_enabled, false) then
    return;
  end if;

  if kw_list is null or array_length(kw_list, 1) is null then
    return;
  end if;

  haystack := lower(coalesce(p_text, ''));
  if length(trim(haystack)) = 0 then
    return;
  end if;

  foreach kw in array kw_list loop
    if length(trim(kw)) >= 3 and position(lower(trim(kw)) in haystack) > 0 then
      raise exception 'MODERATION_BLOCKLIST: Pesan DM ditolak oleh sistem moderasi otomatis.';
    end if;
  end loop;
end;
$$;

-- 3. Trigger BEFORE INSERT pada public.messages (pesan DM lanjutan)
create or replace function public.enforce_dynamic_blocklist_messages()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.assert_dm_blocklist_clean(new.text);
  return new;
end;
$$;

drop trigger if exists trg_dynamic_blocklist_messages on public.messages;
create trigger trg_dynamic_blocklist_messages
  before insert on public.messages
  for each row
  execute function public.enforce_dynamic_blocklist_messages();

-- 4. Trigger BEFORE INSERT pada public.conversations (mencegah DM Request spam membuat ghost request)
create or replace function public.enforce_dynamic_blocklist_conversations()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.assert_dm_blocklist_clean(new.last_message);
  return new;
end;
$$;

drop trigger if exists trg_dynamic_blocklist_conversations on public.conversations;
create trigger trg_dynamic_blocklist_conversations
  before insert on public.conversations
  for each row
  execute function public.enforce_dynamic_blocklist_conversations();

-- 5. Update RPC admin_get_dashboard agar mengembalikan status dm_blocklist_enabled ke Hushfren HQ
create or replace function public.admin_get_dashboard(p_passkey text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare
  v_stats jsonb;
  v_config jsonb;
  v_reports jsonb;
  v_posts jsonb;
  v_replies jsonb;
begin
  perform public.assert_hushfren_admin(p_passkey);

  with contributors as (
    select author_uid as uid, created_at from public.posts
    union all
    select author_uid as uid, created_at from public.replies
    union all
    select sender_uid as uid, created_at from public.messages
  )
  select jsonb_build_object(
    'visible_posts', (select count(*) from public.posts where is_hidden = false),
    'hidden_posts', (select count(*) from public.posts where is_hidden = true),
    'total_replies', (select count(*) from public.replies),
    'open_reports', (select count(*) from public.content_reports where status = 'open'),
    'dau_auth', (select count(distinct id) from auth.users where coalesce(last_sign_in_at, created_at) >= now() - interval '1 day'),
    'wau_auth', (select count(distinct id) from auth.users where coalesce(last_sign_in_at, created_at) >= now() - interval '7 days'),
    'mau_auth', (select count(distinct id) from auth.users where coalesce(last_sign_in_at, created_at) >= now() - interval '30 days'),
    'dau_contrib', (select count(distinct uid) from contributors where created_at >= now() - interval '1 day'),
    'wau_contrib', (select count(distinct uid) from contributors where created_at >= now() - interval '7 days'),
    'mau_contrib', (select count(distinct uid) from contributors where created_at >= now() - interval '30 days')
  ) into v_stats;

  select jsonb_build_object(
    'auto_hide_threshold', auto_hide_threshold,
    'blocked_keywords', blocked_keywords,
    'dm_blocklist_enabled', coalesce(dm_blocklist_enabled, true)
  ) into v_config
  from public.moderation_config
  where id = 1;

  select coalesce(jsonb_agg(row_to_json(r)), '[]'::jsonb) into v_reports
  from (
    select
      cr.target_type,
      cr.target_id,
      max(cr.post_id::text) as post_id,
      count(*) as report_count,
      array_agg(distinct cr.reason) as reasons,
      max(cr.created_at) as latest_at,
      coalesce(
        p.content,
        rp.content,
        max(cr.snippet)
      ) as content,
      coalesce(p.anon_label, rp.anon_label, 'Anon') as anon_label,
      coalesce(p.region, 'id') as region,
      coalesce(p.is_hidden, false) as is_hidden
    from public.content_reports cr
    left join public.posts p on cr.target_type = 'post' and p.id = cr.target_id
    left join public.replies rp on cr.target_type = 'reply' and rp.id = cr.target_id
    where cr.status = 'open'
    group by cr.target_type, cr.target_id, p.content, rp.content, p.anon_label, rp.anon_label, p.region, p.is_hidden
    order by count(*) desc, max(cr.created_at) desc
    limit 50
  ) r;

  select coalesce(jsonb_agg(row_to_json(p)), '[]'::jsonb) into v_posts
  from (
    select id, region, anon_label, topic_tag, card_style, content, likes_count, replies_count, is_hidden, created_at
    from public.posts
    order by created_at desc
    limit 80
  ) p;

  select coalesce(jsonb_agg(row_to_json(rp)), '[]'::jsonb) into v_replies
  from (
    select id, post_id, anon_label, content, created_at
    from public.replies
    order by created_at desc
    limit 60
  ) rp;

  return jsonb_build_object(
    'stats', v_stats,
    'config', v_config,
    'reports', v_reports,
    'posts', v_posts,
    'replies', v_replies
  );
end;
$$;

grant execute on function public.admin_get_dashboard(text) to authenticated;

-- 6. RPC Admin khusus Pause / Aktifkan ulang Filter DM (1-klik dari Hushfren HQ)
create or replace function public.admin_set_dm_blocklist(
  p_passkey text,
  p_enabled boolean
)
returns boolean
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.assert_hushfren_admin(p_passkey);

  update public.moderation_config
  set dm_blocklist_enabled = coalesce(p_enabled, false),
      updated_at = now()
  where id = 1;

  return true;
end;
$$;

grant execute on function public.admin_set_dm_blocklist(text, boolean) to authenticated;

-- =============================================================================
-- CARA PAUSE ATAU REVOKE PERMANEN (JIKA TRIAL DIRASA TIDAK DIBUTUHKAN):
--
-- 1) PAUSE SEMENTARA (paling gampang):
--    Tinggal klik tombol "Jeda Filter DM" di Hushfren HQ (/admin -> Auto-Moderasi).
--    Atau lewat SQL:
--      update public.moderation_config set dm_blocklist_enabled = false where id = 1;
--
-- 2) REVOKE / COPOT PERMANEN (bersih 100% seperti semula):
--      drop trigger if exists trg_dynamic_blocklist_messages on public.messages;
--      drop trigger if exists trg_dynamic_blocklist_conversations on public.conversations;
--      drop function if exists public.enforce_dynamic_blocklist_messages();
--      drop function if exists public.enforce_dynamic_blocklist_conversations();
--      drop function if exists public.assert_dm_blocklist_clean(text);
--      drop function if exists public.admin_set_dm_blocklist(text, boolean);
-- =============================================================================
