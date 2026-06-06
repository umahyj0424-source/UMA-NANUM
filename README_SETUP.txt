굿즈 교환·나눔 보드 - Google Sheets 연동형 설치 안내
=====================================================

구성 파일
---------
1. index.html
   - GitHub Pages 또는 Netlify에 올릴 정적 사이트 파일입니다.
   - 설정 탭에서 Google Sheets CSV URL과 Apps Script Web App URL을 입력합니다.

2. Code.gs
   - Google Apps Script에 붙여넣는 서버 역할 코드입니다.
   - 사용자가 사이트에서 글을 등록하면 Google Sheets에 행을 추가합니다.

전체 구조
---------
사용자 브라우저
  → index.html
  → 목록 읽기: Google Sheets 공개 CSV
  → 글 등록: Apps Script Web App URL
  → 실제 문의: 오픈카톡 링크 또는 디시 글 링크

1단계: Google Sheets 만들기
--------------------------
1. 새 Google Sheets를 만듭니다.
2. 시트 이름을 Posts로 바꿉니다.
3. 첫 행에 아래 열 이름을 그대로 넣습니다.

id, createdAt, nickname, title, status, tradeMethod, haveText, wantText, tags, location, contactType, contactLink, imageUrl, note

권장 상태값:
- 교환중
- 예약중
- 완료
- 숨김

status를 숨김으로 바꾸면 사이트에서 기본 목록에 노출되지 않습니다.

2단계: Apps Script 설정
----------------------
1. Google Sheets에서 확장 프로그램 > Apps Script를 엽니다.
2. Code.gs 파일 내용을 붙여넣습니다.
3. SHEET_ID 값을 본인 시트 ID로 바꿉니다.

예시:
https://docs.google.com/spreadsheets/d/1AbCdEfGhIjK.../edit

위 주소에서 /d/ 와 /edit 사이의 값이 SHEET_ID입니다.

4. 저장합니다.
5. 배포 > 새 배포 > 유형: 웹 앱을 선택합니다.
6. 실행 권한은 본인, 액세스 권한은 모든 사용자로 둡니다.
7. 배포 후 나오는 Web App URL을 복사합니다.
8. index.html의 설정 탭에 붙여넣습니다.

3단계: Google Sheets CSV 공개
----------------------------
방법 A: 웹에 게시
1. Google Sheets에서 파일 > 공유 > 웹에 게시를 선택합니다.
2. Posts 시트를 CSV 형식으로 게시합니다.
3. 생성된 CSV URL을 index.html의 설정 탭에 붙여넣습니다.

방법 B: 직접 CSV export URL 사용
시트가 링크 공개 상태라면 아래 형태도 사용할 수 있습니다.

https://docs.google.com/spreadsheets/d/시트ID/export?format=csv&gid=시트GID

gid는 시트 탭별 ID입니다.
처음 만든 첫 번째 시트는 보통 gid=0인 경우가 많습니다.

4단계: 사이트 배포
-----------------
GitHub Pages에 올릴 경우:
1. 이 index.html을 저장소 루트에 올립니다.
2. Settings > Pages에서 배포 브랜치를 지정합니다.
3. 배포된 사이트에 접속합니다.
4. 시트 설정 탭에서 CSV URL과 Apps Script URL을 입력하고 저장합니다.

운영 팁
-------
- 거래 문의는 사이트 내 채팅 대신 오픈카톡/디시 링크로 이동시키는 방식입니다.
- 분탕/광고가 걱정되면 Google Sheets에서 직접 status를 숨김으로 바꾸면 됩니다.
- ADMIN_KEY를 Code.gs에 넣으면, 같은 키를 사이트 설정 탭에도 넣어야 등록됩니다.
- 다만 ADMIN_KEY는 정적 사이트에 저장되는 값이라 완전한 보안 수단은 아닙니다.
- 더 강한 운영 기능이 필요하면 Supabase/Firebase로 확장하는 편이 좋습니다.

주의
----
- 공개 CSV 방식은 시트 내용이 외부에 공개되는 구조입니다.
- 전화번호, 주소, 실명 같은 민감한 개인정보는 넣지 않는 방식으로 운영하세요.
- Apps Script 웹앱은 배포 설정이 틀리면 등록이 되지 않을 수 있습니다.
