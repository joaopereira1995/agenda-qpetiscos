begin;
-- Real authenticated-role check, separate transaction after candidate schema setup.
do $setup$
declare u uuid; d uuid; o public.qp_orders%rowtype; l public.table_layouts%rowtype;
begin
 select user_id into strict u from public.devices where platform='system' limit 1;
 select id into strict d from public.devices where user_id=u and platform<>'system' limit 1;
 select p.* into strict o from public.qp_orders p join public.table_groups g on g.id=p.group_id and g.user_id=p.user_id join public.table_layouts ll on ll.id=g.layout_id and ll.user_id=p.user_id where p.user_id=u and p.state='active' and ll.closed_at is not null limit 1;
 select ll.* into strict l from public.table_layouts ll join public.table_groups g on g.layout_id=ll.id and g.user_id=ll.user_id where g.id=o.group_id;
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 perform set_config('qa.device',d::text,true);perform set_config('qa.order',o.id::text,true);perform set_config('qa.group',o.group_id::text,true);perform set_config('qa.date',l.service_date::text,true);perform set_config('qa.service',l.service,true);
end $setup$;
set local role authenticated;
do $auth$
declare d uuid:=current_setting('qa.device')::uuid; o uuid:=current_setting('qa.order')::uuid; g uuid:=current_setting('qa.group')::uuid; dt date:=current_setting('qa.date')::date; svc text:=current_setting('qa.service'); t uuid:=gen_random_uuid(); r jsonb;
begin
 select j into strict r from jsonb_array_elements(public.qp_order_directory('active',dt,svc,'',0)) j where j->>'id'=o::text;
 if r->>'can_edit'<>'true' then raise exception 'QA directory auth';end if;
 r:=public.qp_b6_read(dt,svc);if not exists(select 1 from jsonb_array_elements(r->'occupancies') x where x->>'group_id'=g::text and x->>'order_active'='true') then raise exception 'QA closed read';end if;
 r:=public.qp_order_edit_lock_v3(g,d,t,'joao',false,false);if r->>'acquired'<>'true' then raise exception 'QA actual role lock';end if;
 perform public.qp_order_edit_lock_v3(g,d,t,'joao',true,true);
 begin perform public.qp_order_advanced_move('reopen',o,g,1,1,null,gen_random_uuid(),'joao',gen_random_uuid());raise exception 'QA invalid actor accepted';exception when insufficient_privilege then null;end;
 begin perform public.qp_order_advanced_geometry(dt,svc,gen_random_uuid(),'joao',1,'[]','join',array[g,g],g,'{}',gen_random_uuid());raise exception 'QA invalid geometry actor';exception when insufficient_privilege then null;end;
 if has_function_privilege('anon','public.qp_order_advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid)','execute') or has_function_privilege('anon','public.qp_order_edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean)','execute') or has_table_privilege('authenticated','qp_orders_private.draft_claims','SELECT') or has_table_privilege('authenticated','qp_orders_private.occupancy_reservations','INSERT') then raise exception 'QA privilege';end if;
end $auth$;
reset role;
rollback;
