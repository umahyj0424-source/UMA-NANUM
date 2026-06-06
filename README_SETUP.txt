굿즈 교환·나눔 보드 - Supabase 버전 설치 안내
================================================

구성 파일
---------
1. index.html
   - GitHub Pages / Netlify / Vercel 등에 올릴 정적 사이트입니다.
   - 브라우저에서 Supabase Project URL과 anon public key를 입력해 연결합니다.

2. supabase_schema.sql
   - Supabase SQL Editor에서 실행할 DB 스키마입니다.
   - goods_posts 테이블, 공개 조회용 view, 등록/수정/숨김 RPC 함수를 만듭니다.

전체 구조
---------
사용자 브라우저
  → index.html
  → Supabase anon public key로 연결
  → 목록 읽기: goods_posts_public view
  → 글 등록: create_goods_post RPC
  → 글 수정: update_goods_post RPC + 수정 토큰
  → 글 숨김: hide_goods_post RPC + 수정 토큰
  → 실제 문의: 오픈카톡 링크 또는 디시 글 링크

1단계: Supabase 프로젝트 만들기
------------------------------
1. https://supabase.com 에서 새 프로젝트를 만듭니다.
2. 왼쪽 메뉴에서 SQL Editor를 엽니다.
3. supabase_schema.sql 전체를 붙여넣고 실행합니다.

2단계: URL과 anon key 확인
--------------------------
1. Project Settings > API로 이동합니다.
2. Project URL을 복사합니다.
3. anon public key를 복사합니다.
4. index.html 사이트의 Supabase 설정 탭에 붙여넣고 저장합니다.

중요:
- service_role key는 절대 HTML/JS/GitHub에 넣으면 안 됩니다.
- 브라우저에 넣는 키는 anon public key만 사용합니다.

3단계: 사이트 배포
-----------------
GitHub Pages:
1. index.html을 저장소 루트에 올립니다.
2. Settings > Pages에서 배포 브랜치를 지정합니다.
3. 배포된 사이트에 접속합니다.
4. Supabase 설정 탭에 URL과 anon key를 넣습니다.

Netlify:
1. index.html을 드래그 앤 드롭하거나 GitHub 저장소를 연결합니다.
2. 사이트 접속 후 Supabase 설정을 입력합니다.

운영 방식
---------
- 사용자가 글을 등록하면 수정 토큰이 한 번 표시됩니다.
- 작성자는 이 토큰으로 글을 수정하거나 완료/숨김 처리할 수 있습니다.
- 토큰을 잃어버리면 관리자가 Supabase Table Editor에서 직접 수정해야 합니다.
- 문제 글은 status를 '숨김'으로 바꾸면 목록에서 사라집니다.
- 실제 거래 문의는 오픈카톡 또는 디시 글 링크로 받습니다.

보안 메모
---------
- goods_posts 테이블은 anon/authenticated에 직접 권한을 주지 않습니다.
- 공개 목록은 goods_posts_public view로만 노출합니다.
- edit_token 원문은 저장하지 않고 sha256 해시만 저장합니다.
- 익명 게시판이라 스팸 방지는 완전하지 않습니다.
- 운영 규모가 커지면 Cloudflare Turnstile, Supabase Edge Function, 신고 테이블, 관리자 로그인 기능을 추가하는 편이 좋습니다.

문제 해결
---------
1. 목록이 안 보임
   - SQL을 실행했는지 확인
   - Supabase URL과 anon key가 맞는지 확인
   - goods_posts_public view가 생성되었는지 확인

2. 등록이 안 됨
   - create_goods_post 함수가 생성되었는지 확인
   - RPC 권한 grant가 실행되었는지 확인
   - contactLink가 https:// 또는 http:// 로 시작하는지 확인

3. 수정/숨김이 안 됨
   - 글 ID와 수정 토큰이 맞는지 확인
   - 등록 직후 표시된 토큰을 사용했는지 확인


이번 수정판 추가 안내
--------------------
1. 등록 오류 수정
   - function gen_random_bytes(integer) does not exist 오류를 수정했습니다.
   - 원인은 Supabase에서 pgcrypto 함수가 extensions 스키마에 있는데, 함수 search_path가 public만 보고 있었기 때문입니다.

2. 기존 프로젝트에 적용할 때
   - supabase_fix_admin_patch.sql 파일 전체를 Supabase SQL Editor에서 실행하세요.
   - 실행 후 마지막 주석 예시처럼 관리자 키를 직접 설정하세요.

예:
select public.set_goods_admin_key('내가쓸관리자키1234');

3. 사이트에서 관리자 삭제 사용
   - index.html 새 버전을 배포하세요.
   - Supabase 설정 탭에 관리자 키를 입력하고 저장하세요.
   - 목록 카드의 '관리자 삭제' 버튼으로 DB에서 완전 삭제할 수 있습니다.

주의:
- 관리자 키는 service_role key가 아닙니다.
- service_role / secret key는 절대 HTML에 넣지 마세요.
- 관리자 키는 직접 정한 문자열이며, DB에는 해시만 저장됩니다.
