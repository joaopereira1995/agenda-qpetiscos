-- Optional table assignment. Apply on TEST first; PROD only by owner.
BEGIN;
ALTER TABLE public.events ADD COLUMN table_number integer;
ALTER TABLE public.events ADD CONSTRAINT events_table_number_check
  CHECK (table_number IS NULL OR (type = 'reserva' AND table_number BETWEEN 1 AND 9999));
-- Old clients do not send table_number when converting reservations to takeaways.
CREATE FUNCTION public.qp_clear_table_on_takeaway() RETURNS trigger
LANGUAGE plpgsql SET search_path TO '' AS $$
BEGIN
  IF OLD.type IS DISTINCT FROM NEW.type AND NEW.type = 'takeaway' THEN
    NEW.table_number := NULL;
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER qp_clear_table_on_takeaway
  BEFORE UPDATE OF type ON public.events
  FOR EACH ROW EXECUTE FUNCTION public.qp_clear_table_on_takeaway();
COMMIT;
