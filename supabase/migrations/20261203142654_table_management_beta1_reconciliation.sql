DO $$
DECLARE n integer;
BEGIN
SELECT count(*) INTO n FROM pg_class c JOIN pg_namespace s ON s.oid=c.relnamespace WHERE s.nspname='public' AND c.relkind='r' AND c.relrowsecurity AND c.relname IN ('table_units','table_layouts','table_groups','table_group_members','table_occupancy','table_history');
IF n<>6 THEN RAISE EXCEPTION 'Missing tables or RLS'; END IF;
SELECT count(*) INTO n FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid JOIN pg_namespace s ON s.oid=c.relnamespace WHERE s.nspname='public' AND i.indisvalid AND i.indisready AND c.relname IN ('events_table_group_owner_idx','table_members_group_owner_idx','table_members_unit_owner_idx','table_groups_layout_owner_idx','table_history_device_owner_idx','table_history_layout_owner_idx','table_occupancy_event_owner_idx','table_occupancy_group_owner_idx');
IF n<>8 THEN RAISE EXCEPTION 'Missing indexes'; END IF;
IF NOT EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid='public.events'::regclass AND attname='table_group_id' AND NOT attisdropped) OR NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='public.events'::regclass AND tgname='qp_guard_event_table_group' AND tgenabled='O') THEN RAISE EXCEPTION 'Missing event integration'; END IF;
END $$;