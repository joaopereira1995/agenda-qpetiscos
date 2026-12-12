-- Candidate, depends on operations migration.
begin;
CREATE OR REPLACE FUNCTION qp_orders_private.kitchen_read(p_device uuid, p_profile text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=public.qp_perf_require_actor(p_device,p_profile);
begin
 return coalesce((select jsonb_agg(to_jsonb(x) order by x.arrived_at,x.id) from (
 select o.id,o.revision,o.created_at arrived_at,o.updated_at,g.table_number,l.service_date,l.service,o.notes,
 coalesce(k.seen_revision,0) seen_revision,coalesce(k.hidden_revision,0) hidden_revision,
 coalesce((select jsonb_agg(jsonb_build_object('action',r.operation,'from',r.operation_data->'from'->'number','to',r.operation_data->'to'->'number') order by r.revision) from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.revision>coalesce(k.seen_revision,0) and r.operation in ('transfer','reopen')),'[]'::jsonb) table_changes,
 coalesce((select jsonb_agg(jsonb_build_object('id',a->>'id','name',a->>'name','variant',a->>'variant','quantity',a->'quantity','notes',a->>'notes') order by ord) from jsonb_array_elements(o.lines) with ordinality as i(a,ord)),'[]'::jsonb) lines,
 coalesce((select (select coalesce(jsonb_agg(jsonb_build_object('id',a->>'id','name',a->>'name','variant',a->>'variant','quantity',a->'quantity','notes',a->>'notes') order by ord),'[]'::jsonb) from jsonb_array_elements(r.lines) with ordinality as i(a,ord)) from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation in ('submit','transfer','reopen') and r.revision<=coalesce(k.seen_revision,0) order by r.revision desc limit 1),'[]'::jsonb) previous_lines,
 coalesce((select jsonb_agg((select coalesce(jsonb_agg(jsonb_build_object('id',a->>'id','name',a->>'name','variant',a->>'variant','quantity',a->'quantity','notes',a->>'notes') order by ord),'[]'::jsonb) from jsonb_array_elements(r.lines) with ordinality as i(a,ord)) order by r.revision) from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation in ('submit','transfer','reopen') and r.revision>coalesce(k.seen_revision,0) and r.revision<o.revision),'[]'::jsonb) unseen_snapshots,
 coalesce((select r.notes from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation in ('submit','transfer','reopen') and r.revision<=coalesce(k.seen_revision,0) order by r.revision desc limit 1),'') previous_notes,
 (select r.author_profile from public.qp_order_revisions r where r.user_id=u and r.order_id=o.id and r.operation in ('submit','transfer','reopen') order by r.revision desc limit 1) author_profile
 from public.qp_orders o join public.table_groups g on g.id=o.group_id and g.user_id=o.user_id join public.table_layouts l on l.id=g.layout_id and l.user_id=o.user_id
 left join qp_orders_private.kitchen_state k on k.user_id=o.user_id and k.order_id=o.id
 where o.user_id=u and o.state='active'
 )x),'[]'::jsonb);
end $function$;
commit;
