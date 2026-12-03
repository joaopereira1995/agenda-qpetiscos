-- Foundation installation on a database without this module. Already applied in TEST; do not rerun. PROD requires explicit release authorization.
BEGIN;
CREATE TABLE public.table_units (
 user_id uuid NOT NULL REFERENCES auth.users(id), unit_id text NOT NULL,
 x integer NOT NULL, y integer NOT NULL, w integer NOT NULL CHECK(w>0), h integer NOT NULL CHECK(h>0),
 PRIMARY KEY(user_id,unit_id)
);
CREATE TABLE public.table_layouts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL REFERENCES auth.users(id),
 service_date date NOT NULL, service text NOT NULL CHECK(service IN ('lunch','dinner')),
 revision bigint NOT NULL DEFAULT 0 CHECK(revision>=0), closed_at timestamptz,
 UNIQUE(id,user_id), UNIQUE(user_id,service_date,service)
);
CREATE TABLE public.table_groups (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL, layout_id uuid NOT NULL,
 table_number integer NOT NULL CHECK(table_number>0),
 FOREIGN KEY(layout_id,user_id) REFERENCES public.table_layouts(id,user_id),
 UNIQUE(id,layout_id,user_id), UNIQUE(id,user_id), UNIQUE(layout_id,table_number) DEFERRABLE INITIALLY IMMEDIATE
);
CREATE TABLE public.table_group_members (
 user_id uuid NOT NULL, layout_id uuid NOT NULL, group_id uuid NOT NULL, unit_id text NOT NULL,
 x integer NOT NULL, y integer NOT NULL, rotation integer NOT NULL DEFAULT 0 CHECK(rotation IN (0,90,180,270)),
 PRIMARY KEY(layout_id,unit_id),
 FOREIGN KEY(group_id,layout_id,user_id) REFERENCES public.table_groups(id,layout_id,user_id),
 FOREIGN KEY(user_id,unit_id) REFERENCES public.table_units(user_id,unit_id)
);
CREATE TABLE public.table_occupancy (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL, group_id uuid NOT NULL, event_id uuid NOT NULL,
 occupied_at timestamptz NOT NULL DEFAULT now(), released_at timestamptz,
 FOREIGN KEY(group_id,user_id) REFERENCES public.table_groups(id,user_id),
 FOREIGN KEY(event_id,user_id) REFERENCES public.events(id,user_id),
 CHECK(released_at IS NULL OR released_at>=occupied_at)
);
CREATE UNIQUE INDEX table_occupancy_active_group ON public.table_occupancy(group_id) WHERE released_at IS NULL;
CREATE UNIQUE INDEX table_occupancy_active_event ON public.table_occupancy(event_id) WHERE released_at IS NULL;
CREATE TABLE public.table_history (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL, layout_id uuid NOT NULL, device_id uuid NOT NULL,
 action text NOT NULL, old_data jsonb, new_data jsonb, created_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(layout_id,user_id) REFERENCES public.table_layouts(id,user_id),
 FOREIGN KEY(device_id,user_id) REFERENCES public.devices(id,user_id)
);
ALTER TABLE public.events ADD COLUMN table_group_id uuid;
ALTER TABLE public.events ADD CONSTRAINT events_table_group_owner_fk FOREIGN KEY(table_group_id,user_id) REFERENCES public.table_groups(id,user_id);
ALTER TABLE public.events ADD CONSTRAINT events_table_group_type_check CHECK(table_group_id IS NULL OR type='reserva');
CREATE INDEX events_table_group_idx ON public.events(table_group_id) WHERE table_group_id IS NOT NULL;
-- Beta 1 foundation: no client may establish or replace a group reference.
-- Legacy edits detach an incompatible reference; no automatic reassignment.
CREATE FUNCTION public.qp_guard_event_table_group() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path TO '' AS $$
DECLARE g record;
BEGIN
 IF TG_OP = 'INSERT' THEN
   IF NEW.table_group_id IS NOT NULL THEN RAISE EXCEPTION 'Table assignment RPC not available in Beta 1' USING ERRCODE='42501'; END IF;
   RETURN NEW;
 END IF;
 IF NEW.table_group_id IS DISTINCT FROM OLD.table_group_id THEN
   RAISE EXCEPTION 'Direct table group changes are disabled in Beta 1' USING ERRCODE='42501';
 END IF;
 IF OLD.table_group_id IS NULL THEN RETURN NEW; END IF;
 SELECT l.service_date,l.service,g0.table_number INTO g
 FROM public.table_groups g0 JOIN public.table_layouts l ON l.id=g0.layout_id AND l.user_id=g0.user_id
 WHERE g0.id=OLD.table_group_id AND g0.user_id=OLD.user_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Table group unavailable' USING ERRCODE='23514'; END IF;
 IF NEW.type <> 'reserva' OR NEW.deleted_at IS NOT NULL OR NEW.user_id IS DISTINCT FROM OLD.user_id
 OR NEW.event_date IS DISTINCT FROM g.service_date
 OR (CASE WHEN NEW.event_time < TIME '15:00' THEN 'lunch' ELSE 'dinner' END) IS DISTINCT FROM g.service
 OR NEW.table_number IS DISTINCT FROM g.table_number THEN
   IF EXISTS (SELECT 1 FROM public.table_occupancy o WHERE o.event_id=OLD.id AND o.user_id=OLD.user_id AND o.released_at IS NULL) THEN
     RAISE EXCEPTION 'Active occupancy requires transactional reconciliation' USING ERRCODE='23514';
   END IF;
   NEW.table_group_id := NULL;
 END IF;
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.qp_guard_event_table_group() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER qp_guard_event_table_group BEFORE INSERT OR UPDATE ON public.events
FOR EACH ROW EXECUTE FUNCTION public.qp_guard_event_table_group();
-- Read-only API foundation. Mutations require separately approved transactional RPCs.
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['table_units','table_layouts','table_groups','table_group_members','table_occupancy','table_history'] LOOP
 EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
 EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, anon, authenticated',t);
 EXECUTE format('GRANT SELECT ON public.%I TO authenticated',t);
 EXECUTE format('CREATE POLICY owner_read ON public.%I FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()))',t);
 END LOOP;
END $$;
CREATE INDEX events_table_group_owner_idx ON public.events(table_group_id,user_id);
CREATE INDEX table_members_group_owner_idx ON public.table_group_members(group_id,layout_id,user_id);
CREATE INDEX table_members_unit_owner_idx ON public.table_group_members(user_id,unit_id);
CREATE INDEX table_groups_layout_owner_idx ON public.table_groups(layout_id,user_id);
CREATE INDEX table_history_device_owner_idx ON public.table_history(device_id,user_id);
CREATE INDEX table_history_layout_owner_idx ON public.table_history(layout_id,user_id);
CREATE INDEX table_occupancy_event_owner_idx ON public.table_occupancy(event_id,user_id);
CREATE INDEX table_occupancy_group_owner_idx ON public.table_occupancy(group_id,user_id);
COMMIT;
