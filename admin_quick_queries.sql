-- 빠른 확인 쿼리
select * from public.goods_posts_public order by created_at desc;

-- 관리자가 문제 글 숨기기
-- update public.goods_posts set status = '숨김' where id = '여기에_글_ID';

-- 관리자가 완료 처리
-- update public.goods_posts set status = '완료' where id = '여기에_글_ID';


-- 관리자 키 설정
-- select public.set_goods_admin_key('내가쓸관리자키1234');

-- 관리자 키 변경도 같은 함수로 다시 실행하면 됩니다.
-- select public.set_goods_admin_key('새관리자키5678');
