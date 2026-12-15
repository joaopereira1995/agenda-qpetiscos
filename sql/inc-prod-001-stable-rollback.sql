-- INC-PROD-001 rollback; reintroduces the known retry risk, never run automatically.
-- Exact allowlist: 11 functions, 27 deliberate business conflicts; no data updates.
-- Production baseline digests differ from TEST in two functions. Do not execute this file in TEST.
BEGIN;
SET LOCAL lock_timeout='2s';
SET LOCAL statement_timeout='15s';
DO $patch$
DECLARE r record;fo oid;original text;candidate text;metadata jsonb;changed int:=0;
BEGIN
 FOR r IN SELECT * FROM (VALUES ('public','qp_g2_arrive','e970527627c518ef549c6450d5641494','fc9ad942ca927e94faf23fca3310f439',5),
('public','qp_guard_event_table_group','35c829d296c0224e031e36aaea684fe3','8bfc9b24cb8327b98aff314e64090d6c',1),
('public','qp_perf_event','ff75c7caf4379842776fc9dfd7eae4bf','97da7ed7a71003c133c776fa3186b3fe',4),
('public','qp_perf_note','d23b243f7e03bc53605d5bef174c2be9','d89ba8fbfcbe16468ccadbde20c71131',2),
('qp_tables_b5_private','b63_occupy','109254f6074c89a0b2b8465e3b2782ef','541ddbd03d9c1cb3f3242a015fa6719f',3),
('qp_tables_b5_private','b63_occupy_g2','b31bbbc8f34b6f2ec8bd95177d329a16','36c781b97cb40adf6293e77587b897ad',3),
('qp_tables_b5_private','b6_release','59c6bcbec513690287c0b55df013ca71','17c98dc83891f8c26a9a349c5b712156',2),
('qp_tables_b5_private','lock_owner','31b8e54492695ab7a8a5e6300437620f','f06b8461cda669201bb8d2a641cd56c2',1),
('qp_tables_b5_private','save_layout','1149211676418e279eec78ffa6ca6734','7aa4b661954c6eaed9334e47560f4323',1),
('qp_tables_b5_private','widget_occupy_g2','e7163dc20cd356cf689b8cde2c3260ab','bb36885065a65e7c500f11efa78a6001',3),
('qp_tables_b5_private','widget_release_g2','22a0713d8dc4accae6ab1debf632e565','284f67dfd89c6b327d5885d1309c70a8',2)) AS v(s,n,oldhash,newhash,num) LOOP
 SELECT p.oid,pg_get_functiondef(p.oid),to_jsonb(p)-'prosrc' INTO STRICT fo,original,metadata FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname=r.s AND p.proname=r.n;
 IF md5(original)=r.oldhash THEN CONTINUE; END IF;
 IF md5(original)<>r.newhash THEN RAISE EXCEPTION 'Unexpected definition %.%',r.s,r.n; END IF;
 candidate:=replace(original,'ERRCODE=''PT409''','ERRCODE=''40001''');
 IF md5(candidate)<>r.oldhash OR (length(original)-length(replace(original,'ERRCODE=''PT409''','')))/length('ERRCODE=''PT409''')<>r.num THEN RAISE EXCEPTION 'Unexpected replacement %.%',r.s,r.n; END IF;
 EXECUTE candidate;
 IF md5(pg_get_functiondef(fo))<>r.oldhash OR (SELECT to_jsonb(p)-'prosrc' FROM pg_proc p WHERE oid=fo) IS DISTINCT FROM metadata THEN RAISE EXCEPTION 'Definition/metadata verification failed %.%',r.s,r.n; END IF;
 changed:=changed+1;
 END LOOP;
 RAISE NOTICE 'INC-PROD-001 verified 11 definitions; changed %',changed;
END $patch$;
COMMIT;
