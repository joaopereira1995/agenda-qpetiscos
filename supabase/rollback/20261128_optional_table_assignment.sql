-- Safe application rollback: keep the additive column, check and trigger.
-- Older clients can continue reading and editing reservations; they do not
-- send table_number, so existing table assignments are preserved.
-- Do not DROP the column: this would destroy recorded assignments.
-- A destructive schema rollback requires separate owner approval and backup.
SELECT EXISTS (SELECT 1 FROM information_schema.columns
 WHERE table_schema='public' AND table_name='events' AND column_name='table_number') AS assignment_column_preserved;
