-- TEST only. Build 973 d4f7a22. Reconcile existing installation, never replay DDL.
-- sql/orders-beta3-{reservation-links,draft-claims,operations,ped033,geometry,kitchen,final-guards}.sql
-- Atomic on failure. No application changes to undo. Supersede via a later checkpoint if necessary.
DO $reconcile$
DECLARE r record;
BEGIN
 FOR r IN SELECT * FROM (VALUES
  ('public.qp_b5_save_v3(date,text,uuid,bigint,jsonb,text,text)','3eaf62faa99571bdf14e7b65b493adac'),
  ('public.qp_b5_save(date,text,uuid,bigint,jsonb,text)','cdff1260010bec31f5d20d693d7975e5'),
  ('public.qp_b6_read(date,text)','7b8678d4f9f624cf75b116367d71a7a0'),
  ('public.qp_order_advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid)','949e5edecf669f54ad293600b4795e4c'),
  ('public.qp_order_advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid)','2ad9f5a0ef695fd28645888c7323d32c'),
  ('public.qp_order_directory(text,date,text,text,integer)','3f5c528e0bcf734dc21d2911e6cd3f95'),
  ('public.qp_order_edit_lock_v2(uuid,uuid,uuid,text,boolean)','86cfbb36a317b8aaf34d177dc1e4ae48'),
  ('public.qp_order_edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean)','d94c0bd6e7e56b07e041df98935636f8'),
  ('qp_orders_private.advanced_geometry(date,text,uuid,text,bigint,jsonb,text,uuid[],uuid,jsonb,uuid)','8fb8b90e5e2bd165176be86f1a059aa6'),
  ('qp_orders_private.advanced_move(text,uuid,uuid,bigint,bigint,uuid,uuid,text,uuid)','1131d3190702bd688b0d67c6be2f0c84'),
  ('qp_orders_private.close_order(date,text,uuid,bigint,uuid,uuid,bigint,uuid)','9d51f09de07d9ef22deec82a495b9a4b'),
  ('qp_orders_private.edit_lock_v2(uuid,uuid,uuid,text,boolean)','fd4d2db2d2e047ecaf63ea9e8b0322a9'),
  ('qp_orders_private.edit_lock_v3(uuid,uuid,uuid,text,boolean,boolean)','2718239b04c8020950e82c945e831e65'),
  ('qp_orders_private.edit_lock(uuid,uuid,uuid,boolean)','fca2b33ce535f005221e0a511c765189'),
  ('qp_orders_private.guard_linked_reservation()','cb2ed8a731705baa0764b29c4d0e7822'),
  ('qp_orders_private.has_draft_claim(uuid)','f501e490460f26d390d1493785a5f6fd'),
  ('qp_orders_private.kitchen_read(uuid,text)','90132b9f949a38aca16d8779cb7a2a15'),
  ('qp_orders_private.kitchen_safe_lines(jsonb)','10ef2dcd703d1ad386408ac722ea54b1'),
  ('qp_orders_private.save_layout_with_orders(date,text,uuid,bigint,jsonb,text,text)','68c453f3d57759577f68c6edf1797f71'),
  ('qp_orders_private.submit_locked(uuid,uuid,bigint,uuid,jsonb,text,uuid)','aec2b98359b78adf1cafb2be46da6b87'),
  ('qp_tables_b5_private.b6_close_due(uuid)','017b1cc7759544cf1eb7d5d68f44d131'),
  ('qp_tables_b5_private.b6_release(date,text,uuid,bigint,uuid,uuid)','73cfe4814b1ccaa8403270e6df7806c3'),
  ('qp_tables_b5_private.widget_release_g2(date,text,uuid,bigint,uuid,uuid,text)','4ee1d9df8109294f3ce7b77b9877ef03')
 ) AS v(sig,digest) LOOP
  IF md5(pg_get_functiondef(to_regprocedure(r.sig))) IS DISTINCT FROM r.digest THEN
   RAISE EXCEPTION 'Unexpected definition %',r.sig;
  END IF;
 END LOOP;
 IF (SELECT count(*) FROM pg_class WHERE relnamespace='qp_orders_private'::regnamespace
  AND relname IN ('occupancy_reservations','draft_claims','geometry_operations')
  AND relkind='r' AND relrowsecurity AND NOT has_table_privilege('anon',oid,'SELECT,INSERT,UPDATE,DELETE')
  AND NOT has_table_privilege('authenticated',oid,'SELECT,INSERT,UPDATE,DELETE')) <> 3
 THEN RAISE EXCEPTION 'Unexpected private tables or permissions'; END IF;
 IF NOT EXISTS (SELECT FROM pg_trigger WHERE tgrelid='public.events'::regclass
  AND tgname='qp_guard_combined_reservation' AND tgenabled='O'
  AND tgfoid='qp_orders_private.guard_linked_reservation()'::regprocedure)
 OR NOT EXISTS (SELECT FROM pg_attribute WHERE attrelid='public.qp_order_revisions'::regclass
  AND attname='operation_data' AND atttypid='jsonb'::regtype AND attnotnull AND NOT attisdropped)
 OR NOT EXISTS (SELECT FROM pg_constraint WHERE conrelid='public.qp_orders'::regclass
  AND conname='qp_orders_state_check' AND convalidated AND pg_get_constraintdef(oid) LIKE '%merged%')
 OR NOT EXISTS (SELECT FROM pg_constraint WHERE conrelid='public.qp_order_revisions'::regclass
  AND conname='qp_order_revisions_operation_check' AND convalidated AND pg_get_constraintdef(oid) LIKE '%renumber%')
 THEN RAISE EXCEPTION 'Unexpected reservation or history protections'; END IF;
END
$reconcile$;
