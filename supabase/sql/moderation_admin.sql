-- =============================================================================
-- Hushfren — Auto-Moderation (Reports + Dynamic Blocklist) & Admin Dashboard RPC
-- Jalankan 1x di Supabase Dashboard -> SQL Editor -> New query -> Run
--
-- PENTING: Ganti 'hushfren-admin-2026' di bagian bawah dengan sandi admin
-- pilihanmu sendiri sebelum klik Run!
-- =============================================================================

create extension if not exists pgcrypto;

-- 1. Tabel laporan konten dari pengguna (terhubung ke tombol Report di aplikasi)
create table if not exists public.content_reports (
  id uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('post', 'reply')),
  target_id uuid not null,
  post_id uuid,
  reporter_uid uuid not null,
  reason text not null default 'spam',
  snippet text,
  status text not null default 'open' check (status in ('open', 'resolved', 'dismissed')),
  created_at timestamptz not null default now(),
  unique (target_type, target_id, reporter_uid)
);

create index if not exists idx_content_reports_status_created
  on public.content_reports (status, created_at desc);

create index if not exists idx_content_reports_target
  on public.content_reports (target_type, target_id);

alter table public.content_reports enable row level security;
grant all on table public.content_reports to service_role;

-- 2. Tabel konfigurasi auto-moderasi & hash passkey admin (private, RLS terkunci)
create table if not exists public.moderation_config (
  id integer primary key default 1 check (id = 1),
  auto_hide_threshold integer not null default 3 check (auto_hide_threshold between 1 and 20),
  blocked_keywords text[] not null default array[
    'slot gacor', 'judol', 'maxwin', 'zeus gacor', 'situs slot',
    'rtp live', 'open bo', 'bo murah', 'pinjol ilegal', 'joki pinjol'
  ],
  dm_blocklist_enabled boolean not null default true,
  admin_passkey_hash text not null,
  updated_at timestamptz not null default now()
);

alter table public.moderation_config enable row level security;
grant all on table public.moderation_config to service_role;

-- GANTI 'hushfren-admin-2026' dengan sandi admin rahasia milikmu sendiri!
insert into public.moderation_config (id, auto_hide_threshold, admin_passkey_hash)
values (
  1,
  3,
  crypt('hushfren-admin-2026', gen_salt('bf'))
)
on conflict (id) do nothing;

-- Helper internal untuk memverifikasi sandi admin
create or replace function public.assert_hushfren_admin(p_passkey text)
returns void
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  stored_hash text;
begin
  if p_passkey is null or length(trim(p_passkey)) = 0 then
    raise exception 'Unauthorized: Admin passkey required';
  end if;

  select admin_passkey_hash into stored_hash
  from public.moderation_config
  where id = 1;

  if stored_hash is null then
    raise exception 'Admin config row missing (id=1 not found)';
  end if;

  if crypt(trim(p_passkey), stored_hash) <> stored_hash then
    raise exception 'Unauthorized: Invalid admin passkey';
  end if;
end;
$$;

-- 3. Trigger Auto-Moderasi Kata Terlarang Dinamis (bisa diubah dari /admin tanpa SQL)
create or replace function public.enforce_dynamic_blocklist()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  kw text;
  kw_list text[];
  haystack text;
begin
  select blocked_keywords into kw_list
  from public.moderation_config
  where id = 1;

  if kw_list is null or array_length(kw_list, 1) is null then
    return new;
  end if;

  haystack := lower(coalesce(new.content, ''));
  foreach kw in array kw_list loop
    if length(trim(kw)) >= 3 and position(lower(trim(kw)) in haystack) > 0 then
      raise exception 'Konten ditolak oleh sistem moderasi otomatis.';
    end if;
  end loop;

  return new;
end;
$$;

drop trigger if exists trg_dynamic_blocklist_posts on public.posts;
create trigger trg_dynamic_blocklist_posts
  before insert on public.posts
  for each row
  execute function public.enforce_dynamic_blocklist();

drop trigger if exists trg_dynamic_blocklist_replies on public.replies;
create trigger trg_dynamic_blocklist_replies
  before insert on public.replies
  for each row
  execute function public.enforce_dynamic_blocklist();

-- 3b. Trigger Auto-Moderasi Kata Terlarang untuk DM (bisa dijeda lewat dm_blocklist_enabled)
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

-- 4. RPC Publik: Kirim Laporan + Auto-Hide Otomatis bila >= threshold pelapor unik
create or replace function public.submit_report(
  p_target_type text,
  p_target_id uuid,
  p_post_id uuid default null,
  p_reason text default 'spam',
  p_snippet text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_threshold integer := 3;
  v_count integer := 0;
  v_auto_mod boolean := false;
  v_parent_post uuid;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  if p_target_type not in ('post', 'reply') then
    raise exception 'Invalid target_type';
  end if;

  insert into public.content_reports (
    target_type, target_id, post_id, reporter_uid, reason, snippet, status
  )
  values (
    p_target_type,
    p_target_id,
    coalesce(p_post_id, case when p_target_type = 'post' then p_target_id else null end),
    v_uid,
    left(coalesce(nullif(trim(p_reason), ''), 'spam'), 40),
    left(coalesce(p_snippet, ''), 180),
    'open'
  )
  on conflict (target_type, target_id, reporter_uid) do nothing;

  select coalesce(auto_hide_threshold, 3) into v_threshold
  from public.moderation_config
  where id = 1;

  select count(distinct reporter_uid) into v_count
  from public.content_reports
  where target_type = p_target_type
    and target_id = p_target_id
    and status = 'open';

  if v_count >= v_threshold then
    if p_target_type = 'post' then
      update public.posts
      set is_hidden = true
      where id = p_target_id and is_hidden = false;
      v_auto_mod := true;
    elsif p_target_type = 'reply' then
      delete from public.replies
      where id = p_target_id
      returning post_id into v_parent_post;
      if v_parent_post is not null then
        update public.posts
        set replies_count = greatest(0, coalesce(replies_count, 0) - 1)
        where id = v_parent_post;
      end if;
      v_auto_mod := true;
    end if;

    update public.content_reports
    set status = 'resolved'
    where target_type = p_target_type
      and target_id = p_target_id
      and status = 'open';
  end if;

  return jsonb_build_object(
    'reported', true,
    'report_count', v_count,
    'auto_moderated', v_auto_mod
  );
end;
$$;

grant execute on function public.submit_report(text, uuid, uuid, text, text) to authenticated;

-- 5. RPC Admin: Ambil Semua Data Dashboard (Statistik + DAU/WAU/MAU + Reports + Posts + Replies)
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

-- 6. RPC Admin: Moderasi Post (hide / restore / move_region)
create or replace function public.admin_moderate_post(
  p_passkey text,
  p_post_id uuid,
  p_action text,
  p_region text default null
)
returns boolean
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.assert_hushfren_admin(p_passkey);

  if p_action = 'hide' then
    update public.posts set is_hidden = true where id = p_post_id;
    update public.content_reports
    set status = 'resolved'
    where target_type = 'post' and target_id = p_post_id and status = 'open';
  elsif p_action = 'restore' then
    update public.posts set is_hidden = false where id = p_post_id;
  elsif p_action = 'move_region' and p_region in ('id', 'global') then
    update public.posts set region = p_region where id = p_post_id;
  else
    raise exception 'Unsupported action';
  end if;

  return true;
end;
$$;

grant execute on function public.admin_moderate_post(text, uuid, text, text) to authenticated;

-- 7. RPC Admin: Hapus Komentar
create or replace function public.admin_delete_reply(
  p_passkey text,
  p_reply_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_post_id uuid;
begin
  perform public.assert_hushfren_admin(p_passkey);

  delete from public.replies
  where id = p_reply_id
  returning post_id into v_post_id;

  if v_post_id is not null then
    update public.posts
    set replies_count = greatest(0, coalesce(replies_count, 0) - 1)
    where id = v_post_id;
  end if;

  update public.content_reports
  set status = 'resolved'
  where target_type = 'reply' and target_id = p_reply_id and status = 'open';

  return true;
end;
$$;

grant execute on function public.admin_delete_reply(text, uuid) to authenticated;

-- 8. RPC Admin: Abaikan Laporan
create or replace function public.admin_dismiss_reports(
  p_passkey text,
  p_target_type text,
  p_target_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.assert_hushfren_admin(p_passkey);

  update public.content_reports
  set status = 'dismissed'
  where target_type = p_target_type
    and target_id = p_target_id
    and status = 'open';

  return true;
end;
$$;

grant execute on function public.admin_dismiss_reports(text, text, uuid) to authenticated;

-- 9. RPC Admin: Update Pengaturan Auto-Moderasi (Threshold & Kata Terlarang)
create or replace function public.admin_update_config(
  p_passkey text,
  p_threshold integer,
  p_keywords text[]
)
returns boolean
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform public.assert_hushfren_admin(p_passkey);

  update public.moderation_config
  set auto_hide_threshold = greatest(1, least(20, coalesce(p_threshold, 3))),
      blocked_keywords = coalesce(p_keywords, array[]::text[]),
      updated_at = now()
  where id = 1;

  return true;
end;
$$;

grant execute on function public.admin_update_config(text, integer, text[]) to authenticated;

-- 10. RPC Admin: Pause / Aktifkan ulang Filter Kata Kunci di DM (Mode Trial)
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
