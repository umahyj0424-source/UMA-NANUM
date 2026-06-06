-- 굿즈 교환·나눔 보드 Supabase 스키마
-- Supabase Dashboard > SQL Editor에 전체 실행하세요.

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

-- Supabase에서는 pgcrypto 함수가 extensions 스키마에 있는 경우가 많습니다.
-- 함수 내부 search_path에 extensions를 넣어 gen_random_bytes/digest를 안정적으로 찾게 합니다.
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

create table if not exists public.goods_posts (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  nickname text not null check (char_length(nickname) between 1 and 40),
  title text not null check (char_length(title) between 1 and 120),

  status text not null default '교환중'
    check (status in ('교환중', '예약중', '완료', '숨김')),

  trade_method text not null default '교환'
    check (trade_method in ('교환', '나눔', '교환/나눔', '판매')),

  have_items jsonb not null default '[]'::jsonb,
  want_items jsonb not null default '[]'::jsonb,
  tags text[] not null default '{}',

  location text not null default '',
  contact_type text not null default 'dc'
    check (contact_type in ('kakao', 'dc', 'etc')),

  contact_link text not null
    check (contact_link ~* '^https?://'),

  image_url text not null default '',
  note text not null default '',

  -- 원본 수정 토큰은 저장하지 않고 sha256 해시만 저장합니다.
  edit_token_hash text not null
);

create index if not exists goods_posts_created_at_idx on public.goods_posts (created_at desc);
create index if not exists goods_posts_status_idx on public.goods_posts (status);
create index if not exists goods_posts_tags_idx on public.goods_posts using gin (tags);
create index if not exists goods_posts_have_items_idx on public.goods_posts using gin (have_items);
create index if not exists goods_posts_want_items_idx on public.goods_posts using gin (want_items);

alter table public.goods_posts enable row level security;

-- 프론트에서 테이블을 직접 만지는 것을 막고, 아래 함수/뷰만 사용하게 합니다.
revoke all on table public.goods_posts from anon, authenticated;

drop view if exists public.goods_posts_public;
create view public.goods_posts_public as
select
  id,
  created_at,
  updated_at,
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
  note
from public.goods_posts
where status <> '숨김';

grant select on public.goods_posts_public to anon, authenticated;

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_goods_posts_updated_at on public.goods_posts;
create trigger trg_goods_posts_updated_at
before update on public.goods_posts
for each row
execute function public.touch_updated_at();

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

create or replace function public.update_goods_post(
  p_id uuid,
  p_edit_token text,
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
begin
  update public.goods_posts
  set
    nickname = trim(p_nickname),
    title = trim(p_title),
    status = coalesce(nullif(trim(p_status), ''), status),
    trade_method = coalesce(nullif(trim(p_trade_method), ''), trade_method),
    have_items = coalesce(p_have_items, have_items),
    want_items = coalesce(p_want_items, want_items),
    tags = coalesce(p_tags, tags),
    location = coalesce(trim(p_location), ''),
    contact_type = coalesce(nullif(trim(p_contact_type), ''), contact_type),
    contact_link = trim(p_contact_link),
    image_url = coalesce(trim(p_image_url), ''),
    note = coalesce(trim(p_note), '')
  where id = p_id
    and edit_token_hash = public.hash_edit_token(p_edit_token)
  returning id into v_id;

  if v_id is null then
    return jsonb_build_object('ok', false, 'error', 'Invalid id or edit token');
  end if;

  return jsonb_build_object('ok', true, 'id', v_id);
exception
  when others then
    return jsonb_build_object('ok', false, 'error', sqlerrm);
end;
$$;

create or replace function public.update_goods_post_status(
  p_id uuid,
  p_edit_token text,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  update public.goods_posts
  set status = p_status
  where id = p_id
    and edit_token_hash = public.hash_edit_token(p_edit_token)
    and p_status in ('교환중', '예약중', '완료', '숨김')
  returning id into v_id;

  if v_id is null then
    return jsonb_build_object('ok', false, 'error', 'Invalid id, edit token, or status');
  end if;

  return jsonb_build_object('ok', true, 'id', v_id);
exception
  when others then
    return jsonb_build_object('ok', false, 'error', sqlerrm);
end;
$$;

create or replace function public.hide_goods_post(
  p_id uuid,
  p_edit_token text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  return public.update_goods_post_status(p_id, p_edit_token, '숨김');
end;
$$;

grant execute on function public.create_goods_post(
  text, text, text, text, jsonb, jsonb, text[], text, text, text, text, text
) to anon, authenticated;

grant execute on function public.update_goods_post(
  uuid, text, text, text, text, text, jsonb, jsonb, text[], text, text, text, text, text
) to anon, authenticated;

grant execute on function public.update_goods_post_status(
  uuid, text, text
) to anon, authenticated;

grant execute on function public.hide_goods_post(
  uuid, text
) to anon, authenticated;

-- 샘플 데이터가 필요하면 아래 주석을 풀고 1회 실행하세요.
/*
select public.create_goods_post(
  '교환러A',
  '정글포켓 아크릴로 레드디자이어 굿즈 구함',
  '교환중',
  '교환',
  '[{"name":"정글포켓 아크릴 스탠드","character":"정글포켓","type":"아크릴","condition":"미개봉"}]'::jsonb,
  '[{"name":"레드디자이어 굿즈","character":"레드디자이어","type":"무관","condition":""}]'::jsonb,
  array['우마무스메','정글포켓','레드디자이어','택배가능'],
  '서울 강동 / 택배 가능',
  'dc',
  'https://gall.dcinside.com/',
  '',
  '샘플 글입니다.'
);
*/


-- =========================================================
-- 관리자 키 / 관리자 삭제 기능
-- =========================================================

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

-- set_goods_admin_key는 SQL Editor에서 관리자만 직접 실행하는 용도입니다.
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

-- 관리자 키 설정 예시:
-- 아래 줄에서 원하는 관리자 키로 바꿔서 SQL Editor에서 별도로 실행하세요.
-- select public.set_goods_admin_key('여기에_관리자키를_8자이상으로_넣으세요');
