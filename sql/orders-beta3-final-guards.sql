begin;
CREATE OR REPLACE FUNCTION qp_tables_b5_private.b6_release(p_date date, p_service text, p_group uuid, p_expected_revision bigint, p_expected_occupancy uuid, p_device uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE u uuid:=qp_tables_b5_private.actor(p_device); l public.table_layouts%ROWTYPE; a public.table_occupancy%ROWTYPE; t timestamptz;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.devices WHERE id=p_device AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') OR p_group IS NULL OR p_expected_occupancy IS NULL OR p_expected_revision IS NULL THEN RAISE EXCEPTION 'QP_INVALID_RELEASE' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u); IF EXISTS(SELECT 1 FROM qp_orders_private.draft_claims WHERE user_id=u AND group_id=p_group) THEN RAISE EXCEPTION 'QP_DRAFT_PROTECTED' USING ERRCODE='23514'; END IF; t:=qp_tables_b5_private.b6_now();
 SELECT * INTO l FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service FOR UPDATE;
 IF NOT FOUND OR l.closed_at IS NOT NULL OR l.revision<>p_expected_revision OR NOT qp_tables_b5_private.b6_eligible(p_date,p_service,t) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 SELECT o.* INTO a FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE o.user_id=u AND o.group_id=p_group AND g.layout_id=l.id AND o.id=p_expected_occupancy AND o.released_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 UPDATE public.table_occupancy SET released_at=greatest(t,occupied_at),release_reason='manual',released_by=p_device WHERE id=a.id AND user_id=u;
 UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,p_device,'release',jsonb_build_object('occupancy_id',a.id,'event_id',a.event_id),jsonb_build_object('group_id',p_group));
 RETURN public.qp_b6_read(p_date,p_service);
END $function$
;
CREATE OR REPLACE FUNCTION qp_tables_b5_private.widget_release_g2(p_date date, p_service text, p_group uuid, p_expected_revision bigint, p_expected_occupancy uuid, p_device uuid, p_profile text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE u uuid:=public.qp_perf_require_actor(p_device,p_profile); l public.table_layouts%ROWTYPE; a public.table_occupancy%ROWTYPE; t timestamptz;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.devices WHERE id=p_device AND user_id=u AND platform<>'system') THEN RAISE EXCEPTION 'QP_DEVICE_NOT_AUTHORIZED' USING ERRCODE='42501'; END IF;
 IF p_date IS NULL OR p_service IS NULL OR p_service NOT IN ('lunch','dinner') OR p_group IS NULL OR p_expected_occupancy IS NULL OR p_expected_revision IS NULL THEN RAISE EXCEPTION 'QP_INVALID_RELEASE' USING ERRCODE='22023'; END IF;
 PERFORM qp_tables_b5_private.lock_owner(u); IF EXISTS(SELECT 1 FROM qp_orders_private.draft_claims WHERE user_id=u AND group_id=p_group) THEN RAISE EXCEPTION 'QP_DRAFT_PROTECTED' USING ERRCODE='23514'; END IF; IF EXISTS(SELECT 1 FROM public.qp_orders WHERE user_id=u AND group_id=p_group AND state='active') OR EXISTS(SELECT 1 FROM qp_orders_private.edit_locks WHERE user_id=u AND group_id=p_group AND expires_at>clock_timestamp()) THEN RAISE EXCEPTION 'QP_ORDER_REVIEW_REQUIRED' USING ERRCODE='23514'; END IF; t:=qp_tables_b5_private.b6_now();
 SELECT * INTO l FROM public.table_layouts WHERE user_id=u AND service_date=p_date AND service=p_service FOR UPDATE;
 IF NOT FOUND OR l.closed_at IS NOT NULL OR l.revision<>p_expected_revision OR NOT qp_tables_b5_private.b6_eligible(p_date,p_service,t) THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 SELECT o.* INTO a FROM public.table_occupancy o JOIN public.table_groups g ON g.id=o.group_id AND g.user_id=o.user_id WHERE o.user_id=u AND o.group_id=p_group AND g.layout_id=l.id AND o.id=p_expected_occupancy AND o.released_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'QP_LAYOUT_CONFLICT' USING ERRCODE='40001'; END IF;
 UPDATE public.table_occupancy SET released_at=greatest(t,occupied_at),release_reason='manual',released_by=p_device WHERE id=a.id AND user_id=u;
 UPDATE public.table_layouts SET revision=revision+1 WHERE id=l.id AND user_id=u;
 INSERT INTO public.table_history(user_id,layout_id,device_id,action,old_data,new_data) VALUES(u,l.id,p_device,'release',jsonb_build_object('occupancy_id',a.id,'event_id',a.event_id),jsonb_build_object('group_id',p_group,'profile',p_profile));
 RETURN public.qp_b6_read(p_date,p_service);
END $function$
;
-- Raw release and geometry internals are only callable by trusted wrappers.
revoke execute on function qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid) from public,anon,authenticated;
revoke execute on function qp_tables_b5_private.save_layout(date,text,uuid,bigint,jsonb,text) from public,anon,authenticated;
create function qp_orders_private.save_layout_with_orders(p_date date,p_service text,p_device uuid,p_expected_revision bigint,p_members jsonb,p_action text,p_profile text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid; lid uuid; before_numbers jsonb; out jsonb; x record; ord public.qp_orders%rowtype;
begin
 if p_profile is null then u:=qp_tables_b5_private.actor(p_device); else u:=public.qp_perf_require_actor(p_device,p_profile); end if;
 perform qp_tables_b5_private.lock_owner(u);
 select id into lid from public.table_layouts where user_id=u and service_date=p_date and service=p_service;
 select coalesce(jsonb_object_agg(id::text,table_number),'{}'::jsonb) into before_numbers from public.table_groups where user_id=u and layout_id=lid and retired_at is null;
 if exists(select 1 from public.qp_orders o where o.user_id=u and o.state='active' and before_numbers?o.group_id::text and exists(select 1 from jsonb_to_recordset(p_members) as m(group_id uuid,number integer) where m.group_id=o.group_id and m.number is distinct from (before_numbers->>o.group_id::text)::integer) and (exists(select 1 from qp_orders_private.edit_locks e where e.user_id=u and e.group_id=o.group_id and e.expires_at>clock_timestamp()) or exists(select 1 from qp_orders_private.draft_claims c where c.user_id=u and c.group_id=o.group_id))) then raise exception 'QP_DRAFT_PROTECTED' using errcode='23514'; end if;
 out:=qp_tables_b5_private.save_layout(p_date,p_service,p_device,p_expected_revision,p_members,p_action);
 for x in select o.id,g.id group_id,g.table_number from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id where o.user_id=u and o.state='active' and g.layout_id=lid and g.retired_at is null and before_numbers?g.id::text and g.table_number is distinct from (before_numbers->>g.id::text)::integer loop
 update public.qp_orders set revision=revision+1,updated_at=clock_timestamp() where id=x.id and user_id=u returning * into ord;
 insert into public.qp_order_revisions(user_id,order_id,revision,request_id,device_id,author_profile,lines,total_cents,notes,operation,operation_data) values(u,ord.id,ord.revision,gen_random_uuid(),p_device,p_profile,ord.lines,ord.total_cents,ord.notes,'renumber',jsonb_build_object('from',jsonb_build_object('group_id',x.group_id,'number',before_numbers->x.group_id::text),'to',jsonb_build_object('group_id',x.group_id,'number',x.table_number)));
 end loop;
 return out;
end $$;
revoke all on function qp_orders_private.save_layout_with_orders(date,text,uuid,bigint,jsonb,text,text) from public,anon,authenticated;
grant execute on function qp_orders_private.save_layout_with_orders(date,text,uuid,bigint,jsonb,text,text) to authenticated;
create or replace function public.qp_b5_save(p_date date,p_service text,p_device uuid,p_expected_revision bigint,p_members jsonb,p_action text) returns jsonb language sql set search_path='' as $$select qp_orders_private.save_layout_with_orders(p_date,p_service,p_device,p_expected_revision,p_members,p_action,null)$$;
create function public.qp_b5_save_v3(p_date date,p_service text,p_device uuid,p_expected_revision bigint,p_members jsonb,p_action text,p_profile text) returns jsonb language sql set search_path='' as $$select qp_orders_private.save_layout_with_orders(p_date,p_service,p_device,p_expected_revision,p_members,p_action,p_profile)$$;
revoke all on function public.qp_b5_save_v3(date,text,uuid,bigint,jsonb,text,text) from public,anon,authenticated;
grant execute on function public.qp_b5_save_v3(date,text,uuid,bigint,jsonb,text,text) to authenticated;
commit;
