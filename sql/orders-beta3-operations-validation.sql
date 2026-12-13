-- Rollback-only integration test for transfer/reopen, real TEST data untouched.
begin;
do $qa$
declare u uuid; d uuid; l public.table_layouts%rowtype; a uuid; b uuid; an int; bn int; occ uuid; tok uuid:=gen_random_uuid(); req uuid:=gen_random_uuid(); o uuid; v jsonb; w jsonb; rev bigint; expected bigint; k jsonb; stamp text;
begin
 select user_id into strict u from public.devices where platform='system' limit 1;
 select id into strict d from public.devices where user_id=u and platform<>'system' limit 1;
 select * into strict l from public.table_layouts where user_id=u and closed_at is null and qp_tables_b5_private.b6_eligible(service_date,service,qp_tables_b5_private.b6_now()) limit 1;
 select g.id,g.table_number into strict a,an from public.table_groups g where g.user_id=u and g.layout_id=l.id and g.retired_at is null and not exists(select 1 from public.events e where e.user_id=u and e.event_date=l.service_date and qp_tables_b5_private.service_for(e.event_time)=l.service and e.type='reserva' and not e.completed and e.deleted_at is null and (e.table_group_id=g.id or (e.table_group_id is null and e.table_number=g.table_number))) and not exists(select 1 from public.table_occupancy t where t.user_id=u and t.group_id=g.id and t.released_at is null) and not exists(select 1 from public.qp_orders o where o.user_id=u and o.group_id=g.id and o.state='active') order by g.table_number limit 1;
 select g.id,g.table_number into strict b,bn from public.table_groups g where g.user_id=u and g.layout_id=l.id and g.retired_at is null and g.id<>a and not exists(select 1 from public.events e where e.user_id=u and e.event_date=l.service_date and qp_tables_b5_private.service_for(e.event_time)=l.service and e.type='reserva' and not e.completed and e.deleted_at is null and (e.table_group_id=g.id or (e.table_group_id is null and e.table_number=g.table_number))) and not exists(select 1 from public.table_occupancy t where t.user_id=u and t.group_id=g.id and t.released_at is null) and not exists(select 1 from public.qp_orders o where o.user_id=u and o.group_id=g.id and o.state='active') order by g.table_number limit 1;
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 perform public.qp_g2_occupy(l.service_date,l.service,a,an,l.revision,d);
 select id into strict occ from public.table_occupancy where user_id=u and group_id=a and released_at is null;
 v:=public.qp_order_edit_lock_v3(a,d,tok,'joao',false,false);
 if v->>'acquired'<>'true' then raise exception 'QA lock';end if;
 v:=public.qp_order_submit_v2(a,d,0,gen_random_uuid(),'[{"id":"1-1-1","quantity":2,"notes":"SEM ALHO"},{"id":"12-1-1","quantity":1,"notes":""}]'::jsonb,'QA',tok,'joao');o:=(v->>'id')::uuid;expected:=(v->>'total_cents')::bigint;
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d,'joao')) j where j->>'id'=o::text;
 stamp:=k->>'arrived_at';
 perform public.qp_kitchen_action(d,'joao',o,1,'seen');
 select revision into rev from public.table_layouts where id=l.id;
 begin perform public.qp_order_advanced_move('transfer',o,b,rev,1,occ,d,'joao',req);raise exception 'QA accepted locked';exception when lock_not_available then null;end;
 perform public.qp_order_edit_lock_v3(a,d,tok,'joao',true,true);
 v:=public.qp_order_advanced_move('transfer',o,b,rev,1,occ,d,'joao',req);
 w:=public.qp_order_advanced_move('transfer',o,b,rev,1,occ,d,'joao',req);
 if v is distinct from w or (v->>'total_cents')::bigint<>expected or (v->>'group_id')::uuid<>b then raise exception 'QA transfer';end if;
 if exists(select 1 from public.table_occupancy where user_id=u and group_id=a and released_at is null) or not exists(select 1 from public.table_occupancy where user_id=u and group_id=b and released_at is null) then raise exception 'QA occupancy';end if;
 select j into strict k from jsonb_array_elements(public.qp_kitchen_read(d,'joao')) j where j->>'id'=o::text;
 if k->>'arrived_at'<>stamp or k->>'table_number'<>bn::text or k->'table_changes'->0->>'action'<>'transfer' or k->'table_changes'->0->>'from'<>an::text or k->'table_changes'->0->>'to'<>bn::text or k->'lines' is distinct from k->'previous_lines' or exists(select 1 from jsonb_array_elements(k->'lines') x where x?'cents') then raise exception 'QA kitchen transfer';end if;
 if (select count(*) from public.qp_order_revisions where order_id=o)<>2 then raise exception 'QA duplicate';end if;
 begin perform public.qp_order_advanced_move('transfer',o,a,rev,1,occ,d,'joao',req);raise exception 'QA request conflict';exception when invalid_parameter_value then null;end;
 select revision into rev from public.table_layouts where id=l.id;
 perform public.qp_order_close(l.service_date,l.service,b,rev,(v->>'occupancy_id')::uuid,d,2,gen_random_uuid());
 select revision into rev from public.table_layouts where id=l.id;
 v:=public.qp_order_advanced_move('reopen',o,b,rev,3,null,d,'miguel',gen_random_uuid());
 if (v->>'revision')::int<>4 or (v->>'total_cents')::bigint<>expected or not exists(select 1 from public.qp_orders where id=o and state='active' and group_id=b) then raise exception 'QA reopen';end if;
 if has_function_privilege('anon','public.qp_order_advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid)','execute') then raise exception 'QA anon';end if;
end $qa$;
rollback;
