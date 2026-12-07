-- CANDIDATO; apenas após autorização de recuperação, parar worker B6 antes de avaliar rollback.
-- Não parar cron de notificações ou de conclusão automática. Não alterar dados.
BEGIN;
DO $stop$ DECLARE jid bigint; BEGIN
 IF current_user<>'postgres' THEN RAISE EXCEPTION 'QP_B6_REVIEW_OWNER'; END IF;
 SELECT jobid INTO jid FROM cron.job WHERE jobname='qpetiscos-test-close-table-services-b6';
 IF jid IS NOT NULL THEN PERFORM cron.unschedule(jid); END IF;
END $stop$;
COMMIT;
