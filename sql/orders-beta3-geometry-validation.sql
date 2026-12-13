begin;
do $qa$
declare u uuid; d uuid; l public.table_layouts%rowtype; a uuid;b uuid; fresh uuid:=gen_random_uuid(); tok uuid:=gen_random_uuid();o1 uuid;o2 uuid;res jsonb;req uuid:=gen_random_uuid();mem jsonb;before_mem jsonb;expected jsonb;rev bigint; total bigint; k jsonb; stamp text; keep_id uuid;
begin
 select user_id into strict u from public.devices where platform='system' limit 1;
 select id into strict d from public.devices where user_id=u and platform<>'system' limit 1;
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 execute format('create or replace function qp_tables_b5_private.b6_now() returns timestamptz language sql set search_path='''' as %L','select ''2027-01-19 12:00:00+00''::timestamptz');
 perform public.qp_g2_init('2027-01-19','lunch',d);
 select * into strict l from public.table_layouts where user_id=u and service_date='2027-01-19' and service='lunch';
 select id into strict a from public.table_groups where layout_id=l.id and table_number=2;
 select id into strict b from public.table_groups where layout_id=l.id and table_number=3;
 perform public.qp_g2_occupy(l.service_date,l.service,a,2,l.revision,d);
 select revision into rev from public.table_layouts where id=l.id;
 perform public.qp_g2_occupy(l.service_date,l.service,b,3,rev,d);
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',false,false);
 res:=public.qp_order_submit_v2(a,d,0,gen_random_uuid(),'[{"id":"1-1-1","quantity":2,"notes":"SEM ALHO"}]'::jsonb,'Primeiro',tok,'joao');o1:=(res->>'id')::uuid;total:=(res->>'total_cents')::bigint;
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',true,true);
 perform public.qp_order_edit_lock_v3(b,d,tok,'miguel',false,false);
 res:=public.qp_order_submit_v2(b,d,0,gen_random_uuid(),'[{"id":"12-1-1","quantity":3,"notes":""}]'::jsonb,'Segundo',tok,'miguel');o2:=(res->>'id')::uuid;total:=total+(res->>'total_cents')::bigint;
 perform public.qp_order_edit_lock_v3(b,d,tok,'miguel',true,true);
 perform public.qp_kitchen_action(d,'joao',o1,1,'seen');perform public.qp_kitchen_action(d,'miguel',o2,1,'seen');
 select min(j->>'arrived_at') into stamp from jsonb_array_elements(public.qp_kitchen_read(d,'joao')) j where j->>'id' in (o1::text,o2::text);
 select revision into rev from public.table_layouts where id=l.id;
 select jsonb_agg(jsonb_build_object('group_id',m.group_id,'number',g.table_number,'unit_id',m.unit_id,'x',m.x,'y',m.y,'rotation',m.rotation) order by m.unit_id) into before_mem from public.table_group_members m join public.table_groups g on g.id=m.group_id and g.user_id=m.user_id where m.user_id=u and m.layout_id=l.id;
 select jsonb_agg(jsonb_build_object('group_id',case when m.group_id=b then a else m.group_id end,'number',case when g.table_number=3 then 2 when g.table_number>3 then g.table_number-1 else g.table_number end,'unit_id',m.unit_id,'x',m.x,'y',case when m.unit_id='3' then 104 else m.y end,'rotation',m.rotation) order by m.unit_id) into mem from public.table_group_members m join public.table_groups g on g.id=m.group_id and g.user_id=m.user_id where m.user_id=u and m.layout_id=l.id;
 expected:=jsonb_build_object(o1::text,1,o2::text,1);
 -- A dirty claim survives a released/expired edit lock and blocks structural changes.
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',false,false);
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',true,false);
 begin perform public.qp_order_advanced_geometry(l.service_date,l.service,d,'joao',rev,mem,'join',array[a,b],a,expected,req);raise exception 'QA dirty claim accepted';exception when check_violation then null;end;
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',false,false);
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',true,true);
 -- Invalid geometry must roll back all changes even after releasing fixture occupancies.
 begin perform public.qp_order_advanced_geometry(l.service_date,l.service,d,'joao',rev,jsonb_set(mem,'{0,x}','0'),'join',array[a,b],a,expected,req);raise exception 'QA invalid geometry accepted';exception when check_violation then null;end;
 if (select count(*) from public.table_occupancy where user_id=u and group_id=any(array[a,b]) and released_at is null)<>2 then raise exception 'QA atomic rollback';end if;
 res:=public.qp_order_advanced_geometry(l.service_date,l.service,d,'joao',rev,mem,'join',array[a,b],a,expected,req);
 if (res->>'total_cents')::bigint<>total or (select count(*) from public.qp_orders where user_id=u and group_id=any(array[a,b]) and state='active')<>1 or (select count(*) from public.qp_orders where id=any(array[o1,o2]) and state='merged')<>1 then raise exception 'QA merge conservation';end if;
 if res is distinct from public.qp_order_advanced_geometry(l.service_date,l.service,d,'joao',rev,mem,'join',array[a,b],a,expected,req) then raise exception 'QA idempotency';end if;
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d,'joao')) j where j->>'id'=res->>'id';
 if k->>'arrived_at'<>stamp or k->'lines' is distinct from k->'previous_lines' and (select sum((x->>'quantity')::int) from jsonb_array_elements(k->'lines') x)<>(select sum((x->>'quantity')::int) from jsonb_array_elements(k->'previous_lines') x) or k->'table_changes'->0->>'action'<>'join' then raise exception 'QA kitchen merge baseline';end if;
 o1:=(res->>'id')::uuid; rev:=(res->>'layout_revision')::bigint;expected:=jsonb_build_object(o1::text,(res->>'revision')::bigint);
 select jsonb_agg(case when x->>'unit_id'='3' then jsonb_set(x,'{group_id}',to_jsonb(fresh)) else x end) into mem from jsonb_array_elements(before_mem) x;
 res:=public.qp_order_advanced_geometry(l.service_date,l.service,d,'miguel',rev,mem,'split',array[a],fresh,expected,gen_random_uuid());
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d,'miguel')) j where j->>'id'=o1::text;
 if k->>'arrived_at'<>stamp or (select sum((x->>'quantity')::int) from jsonb_array_elements(k->'lines') x)<>(select sum((x->>'quantity')::int) from jsonb_array_elements(k->'previous_lines') x) then raise exception 'QA kitchen split baseline';end if;
 if (res->>'total_cents')::bigint<>total or (res->>'group_id')::uuid<>fresh or not exists(select 1 from public.qp_orders where id=o1 and group_id=fresh and state='active') then raise exception 'QA split conservation';end if;
end $qa$;
rollback;
