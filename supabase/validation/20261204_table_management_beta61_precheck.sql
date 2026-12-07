-- Somente leitura; executar depois de confirmar identidade do TEST. Nenhum dado pessoal é devolvido.
BEGIN READ ONLY;
SELECT jsonb_build_object(
 'groups',(SELECT count(*) FROM public.table_groups),
 'layouts',(SELECT count(*) FROM public.table_layouts),
 'occupancy',(SELECT count(*) FROM public.table_occupancy),
 'released',(SELECT count(*) FROM public.table_occupancy WHERE released_at IS NOT NULL),
 'active',(SELECT count(*) FROM public.table_occupancy WHERE released_at IS NULL),
 'linked_completed',(SELECT count(*) FROM public.events WHERE table_group_id IS NOT NULL AND completed),
 'linked_deleted',(SELECT count(*) FROM public.events WHERE table_group_id IS NOT NULL AND deleted_at IS NOT NULL),
 'bad_links',(SELECT count(*) FROM public.events e JOIN public.table_groups g ON g.id=e.table_group_id AND g.user_id=e.user_id WHERE e.table_number IS DISTINCT FROM g.table_number),
 'empty_groups',(SELECT count(*) FROM public.table_groups g WHERE NOT EXISTS(SELECT 1 FROM public.table_group_members m WHERE m.group_id=g.id AND m.user_id=g.user_id)),
 'b61_archive',to_regclass('qp_tables_b5_private.b61_original_functions'),
 'cron_b6',(SELECT count(*) FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6'),
 'worker',(SELECT tgenabled FROM pg_trigger WHERE tgrelid='public.notification_queue'::regclass AND tgname='qp_wake_notification_worker'),
 'events_digest',(SELECT md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' ORDER BY id),'')) FROM public.events e),
 'layouts_digest',(SELECT md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' ORDER BY id),'')) FROM public.table_layouts e),
 'groups_digest',(SELECT md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' ORDER BY id),'')) FROM public.table_groups e),
 'members_digest',(SELECT md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' ORDER BY layout_id,unit_id),'')) FROM public.table_group_members e),
 'occupancy_digest',(SELECT md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' ORDER BY id),'')) FROM public.table_occupancy e),
 'history_digest',(SELECT md5(coalesce(string_agg(to_jsonb(e)::text,E'\n' ORDER BY id),'')) FROM public.table_history e)
) AS precheck;
ROLLBACK;
