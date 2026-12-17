-- =============================================================================
-- Hushfren — Web Push Subscriptions, Webhook Triggers & Delete Own Reply RPC
-- Jalankan di Supabase Dashboard -> SQL Editor -> Run
-- =============================================================================

-- 1. Push Subscriptions Table & RLS
create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_uid uuid not null,
  anon_label text not null,
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_push_subscriptions_user_uid
  on public.push_subscriptions (user_uid);

create index if not exists idx_push_subscriptions_anon_label
  on public.push_subscriptions (anon_label);

alter table public.push_subscriptions enable row level security;

grant select, insert, update, delete on table public.push_subscriptions to authenticated;
grant all on table public.push_subscriptions to service_role;
grant select on table public.posts to service_role;
grant select on table public.replies to service_role;
grant select on table public.conversations to service_role;

drop policy if exists "Users can view own push subscriptions" on public.push_subscriptions;
create policy "Users can view own push subscriptions"
  on public.push_subscriptions
  for select
  to authenticated
  using (auth.uid() = user_uid);

drop policy if exists "Users can insert own push subscriptions" on public.push_subscriptions;
create policy "Users can insert own push subscriptions"
  on public.push_subscriptions
  for insert
  to authenticated
  with check (auth.uid() = user_uid);

drop policy if exists "Users can update own push subscriptions" on public.push_subscriptions;
create policy "Users can update own push subscriptions"
  on public.push_subscriptions
  for update
  to authenticated
  using (auth.uid() = user_uid)
  with check (auth.uid() = user_uid);

drop policy if exists "Users can delete own push subscriptions" on public.push_subscriptions;
create policy "Users can delete own push subscriptions"
  on public.push_subscriptions
  for delete
  to authenticated
  using (auth.uid() = user_uid);

-- 2. RPC: Safe Upsert Push Subscription (avoids RLS conflict when same device rotates anon session)
create or replace function public.upsert_push_subscription(
  p_anon_label text,
  p_endpoint text,
  p_p256dh text,
  p_auth text
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Unauthorized';
  end if;

  insert into public.push_subscriptions (user_uid, anon_label, endpoint, p256dh, auth, updated_at)
  values (auth.uid(), p_anon_label, p_endpoint, p_p256dh, p_auth, now())
  on conflict (endpoint) do update
    set user_uid = auth.uid(),
        anon_label = excluded.anon_label,
        p256dh = excluded.p256dh,
        auth = excluded.auth,
        updated_at = now();

  return true;
end;
$$;

grant execute on function public.upsert_push_subscription(text, text, text, text) to authenticated;

-- 3. RPC: Delete Own Reply (only comment author can delete + decrements replies_count)
alter table public.replies replica identity full;

create or replace function public.delete_own_reply(target_reply_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  deleted_post_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Unauthorized';
  end if;

  delete from public.replies
  where id = target_reply_id
    and author_uid = auth.uid()
  returning post_id into deleted_post_id;

  if deleted_post_id is null then
    return false;
  end if;

  update public.posts
  set replies_count = greatest(0, coalesce(replies_count, 0) - 1)
  where id = deleted_post_id;

  return true;
end;
$$;

grant execute on function public.delete_own_reply(uuid) to authenticated;

-- 4. Async Webhook Triggers for Edge Function `send-push`
create extension if not exists pg_net with schema extensions;

create or replace function public.notify_send_push_webhook()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  perform net.http_post(
    url := 'https://hcczskxqgebnwquzdhkh.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', 'sb_publishable_X7ol0OC-VGKIe_B4WQK4Fg_q5piV5YJ'
    ),
    body := jsonb_build_object(
      'type', tg_op,
      'table', tg_table_name,
      'schema', tg_table_schema,
      'record', to_jsonb(new)
    )
  );
  return new;
end;
$$;

drop trigger if exists trg_push_on_reply on public.replies;
create trigger trg_push_on_reply
  after insert on public.replies
  for each row
  execute function public.notify_send_push_webhook();

drop trigger if exists trg_push_on_dm_request on public.conversations;
create trigger trg_push_on_dm_request
  after insert on public.conversations
  for each row
  execute function public.notify_send_push_webhook();
