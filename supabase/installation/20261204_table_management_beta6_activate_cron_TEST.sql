-- CANDIDATO. Executar só depois de instalação autorizada e validação; não executar no PASSO 170.
BEGIN;
SET LOCAL lock_timeout='3s';
DO $activation$ BEGIN
 IF current_user<>'postgres' OR to_regprocedure('qp_tables_b5_private.b6_close_due(uuid)') IS NULL OR to_regprocedure('public.qp_b6_release(date,text,uuid,bigint,uuid,uuid)') IS NULL THEN RAISE EXCEPTION 'QP_B6_NOT_READY'; END IF;
 IF EXISTS(SELECT 1 FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6') THEN RAISE EXCEPTION 'QP_B6_CRON_EXISTS'; END IF;
END $activation$;
SELECT cron.schedule('qpetiscos-test-close-table-services-b6','* * * * *','SELECT qp_tables_b5_private.b6_close_due();');
COMMIT;
