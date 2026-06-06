-- 기존 Supabase 프로젝트에 바로 적용하는 수정 패치
-- 1) gen_random_bytes(integer) does not exist 오류 수정
-- 2) 관리자 키 설정/관리자 삭제 기능 추가

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

create or replace function public._goods_random_hex(p_bytes integer)
returns text
language sql
volatile
security definer
set search_path = public, extensions
as $$
  select encode(gen_random_bytes(p_bytes), 'hex')
$$;

create or replace function public._goods_sha256(p_text text)
returns text
language sql
stable
security definer
set search_path = public, extensions
as $$
  select encode(digest(coalesce(p_text, ''), 'sha256'), 'hex')
$$;

create or replace function public.hash_edit_token(token text)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select public._goods_sha256(token)
$$;

create or replace function public.create_goods_post(
  p_nickname text,
  p_title text,
  p_status text,
  p_trade_method text,
  p_have_items jsonb,
  p_want_items jsonb,
  p_tags text[],
  p_location text,
  p_contact_type text,
  p_contact_link text,
  p_image_url text,
  p_note text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_token text := public._goods_random_hex(18);
begin
  insert into public.goods_posts (
    nickname,
    title,
    status,
    trade_method,
    have_items,
    want_items,
    tags,
    location,
    contact_type,
    contact_link,
    image_url,
    note,
    edit_token_hash
  )
  values (
    trim(p_nickname),
    trim(p_title),
    coalesce(nullif(trim(p_status), ''), '교환중'),
    coalesce(nullif(trim(p_trade_method), ''), '교환'),
    coalesce(p_have_items, '[]'::jsonb),
    coalesce(p_want_items, '[]'::jsonb),
    coalesce(p_tags, '{}'),
    coalesce(trim(p_location), ''),
    coalesce(nullif(trim(p_contact_type), ''), 'dc'),
    trim(p_contact_link),
    coalesce(trim(p_image_url), ''),
    coalesce(trim(p_note), ''),
    public.hash_edit_token(v_token)
  )
  returning id into v_id;

  return jsonb_build_object(
    'ok', true,
    'id', v_id,
    'edit_token', v_token
  );
exception
  when others then
    return jsonb_build_object(
      'ok', false,
      'error', sqlerrm
    );
end;
$$;

grant execute on function public.create_goods_post(
  text, text, text, text, jsonb, jsonb, text[], text, text, text, text, text
) to anon, authenticated;

create table if not exists public.goods_admin_config (
  id boolean primary key default true check (id),
  admin_key_hash text not null,
  updated_at timestamptz not null default now()
);

alter table public.goods_admin_config enable row level security;
revoke all on table public.goods_admin_config from anon, authenticated;

create or replace function public.set_goods_admin_key(p_admin_key text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_admin_key is null or char_length(p_admin_key) < 8 then
    return jsonb_build_object('ok', false, 'error', 'Admin key must be at least 8 characters');
  end if;

  insert into public.goods_admin_config (id, admin_key_hash, updated_at)
  values (true, public.hash_edit_token(p_admin_key), now())
  on conflict (id) do update
  set admin_key_hash = excluded.admin_key_hash,
      updated_at = now();

  return jsonb_build_object('ok', true);
end;
$$;

revoke execute on function public.set_goods_admin_key(text) from public, anon, authenticated;

create or replace function public._goods_admin_ok(p_admin_key text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.goods_admin_config
    where id = true
      and admin_key_hash = public.hash_edit_token(p_admin_key)
  )
$$;

revoke execute on function public._goods_admin_ok(text) from public, anon, authenticated;

create or replace function public.admin_delete_goods_post(
  p_id uuid,
  p_admin_key text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_deleted integer;
begin
  if not public._goods_admin_ok(p_admin_key) then
    return jsonb_build_object('ok', false, 'error', 'Invalid admin key');
  end if;

  delete from public.goods_posts
  where id = p_id;

  get diagnostics v_deleted = row_count;

  if v_deleted = 0 then
    return jsonb_build_object('ok', false, 'error', 'Post not found');
  end if;

  return jsonb_build_object('ok', true, 'deleted', v_deleted);
exception
  when others then
    return jsonb_build_object('ok', false, 'error', sqlerrm);
end;
$$;

grant execute on function public.admin_delete_goods_post(uuid, text) to anon, authenticated;

-- 매우 중요:
-- 아래 줄의 관리자 키를 본인이 쓸 값으로 바꿔서 실행하세요.
-- 예: select public.set_goods_admin_key('my-super-admin-key-1234');
-- select public.set_goods_admin_key('여기에_관리자키를_8자이상으로_넣으세요');
