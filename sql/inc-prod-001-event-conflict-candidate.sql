-- INC-PROD-001: targeted emergency candidate, NOT deployed.
-- Preserve the whole function except four deliberately raised business-conflict SQLSTATEs.
-- Direct authenticated SQL trial in TEST: 6/6, rollback verified.
-- Apply only after authorized safeguard, client compatibility checks and backup.
BEGIN;
SET LOCAL lock_timeout = '2s';
SET LOCAL statement_timeout = '10s';
DO $patch$
DECLARE
 original text := pg_get_functiondef('public.qp_perf_event(uuid,text,uuid,jsonb,jsonb)'::regprocedure);
 candidate text;
BEGIN
 IF md5(original) = '97da7ed7a71003c133c776fa3186b3fe' THEN RETURN; END IF;
 IF md5(original) <> 'ff75c7caf4379842776fc9dfd7eae4bf' THEN RAISE EXCEPTION 'INC-PROD-001: unexpected baseline, abort'; END IF;
 candidate := replace(original,'ERRCODE=''40001''','ERRCODE=''PT409''');
 IF md5(candidate) <> '97da7ed7a71003c133c776fa3186b3fe' THEN RAISE EXCEPTION 'INC-PROD-001: unexpected candidate, abort'; END IF;
 EXECUTE candidate;
 IF md5(pg_get_functiondef('public.qp_perf_event(uuid,text,uuid,jsonb,jsonb)'::regprocedure)) <> md5(candidate) THEN RAISE EXCEPTION 'INC-PROD-001: verification failed'; END IF;
END $patch$;
COMMIT;
-- Rollback: only if current definition matches the candidate digest, reverse the exact
-- replacement and require the original digest; reverting reintroduces the retry risk.
-- Do not apply a rollback automatically while the original incident is active.
