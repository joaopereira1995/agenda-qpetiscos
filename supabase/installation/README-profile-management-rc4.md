# Gestão de Perfis RC.4 / Build 959

## Estado e âmbito
TEST `ooctwbyhlpifmldcbvzi`, base RC.3 `059c778b18998f6ad6c792de44e41649c3f75107`. Instalação definitiva efetuada em 06/12/2026, PASSO 193.3, migração `20261206124633 profile_management_rc4`. Este é um registo de uma instalação já efetuada, não uma autorização para a repetir. Nunca executar estes scripts em PROD. O proprietário autoriza e executa separadamente as migrações PROD depois de auditoria própria. Não fazer `supabase db push` indiscriminado, nem sincronizar o ledger por escrita nesta fase.

## Ficheiros
- `../migrations/20261206124633_profile_management_rc4.sql`: envelope operacional histórico, 35 886 bytes, SHA-256 `eace5c6824427bedae86569210fe215ce1393c78b954f2fe2b40d40d4ec3e23a`, idêntico ao statement armazenado em TEST. Contém a instalação rev.3 e guardas de transação, ledger, filas, fingerprints e permissões. Os marcadores são interlocks e não identificam por si só o projeto. Não repetir. A sequência histórica inclui sete entradas anteriores no ledger, e um ficheiro beta3 legado no repositório que não corresponde a entrada individual no ledger TEST; preservar, sem reexecução.
- `20261206_profile_management_rc4_TEST.sql`: instalação original aprovada, SHA-256 `7e9c0b517c474f51250fd72879ffa9e7c5e8cdc12888934487b1e7bbf2fe89ae`.
- `../validation/20261206_profile_management_rc4_isolated_TEST.sql`: validação original rev.3, SHA-256 `7f1a6ba6861934a370d4c90cfca0bc9f7d1d8d500429537a39df28e7d4934e35`. Apenas clone descartável, sem rede, worker, cron ou credenciais operacionais; exige mesma transação que instalação e ROLLBACK obrigatório. Não executar no TEST operacional nem PROD.
- `../validation/20261206_profile_management_rc4_baseline_readonly.sql`: baseline original, SHA-256 `faea80c9394275648f1651960639c07203897fb637ed242b662b9038b19d2b74`. Usar apenas no ensaio isolado aprovado; pode produzir fingerprints de dados.
- `../rollback/20261206_profile_management_rc4_TEST.sql`: rollback compensatório original, SHA-256 `b619dc5ee61eac93f2ab89d68d358eca14a1e50c9a4a585f691affac8e3c6f25`. Não é o rollback transacional do ensaio; preservar autoria e colunas; requer ensaio compensatório separado, nova autorização e ausência de clientes RC.4 ativos. Não executar automaticamente.

Os comentários históricos rev.2 / NOT EXECUTED dos scripts foram mantidos byte a byte; o estado atual é o indicado neste README. O pacote SQL rev.3 original tem SHA-256 `f805fe8eacc4ab5f99fc8870ae5a6d1930ba654d882f4ea650d45fbe1dd72838`.

## Evidência e compatibilidade
Backup TEST #10, Run 47639116049, Artifact 15983650630; restauro isolado 47639450468, REST 15/15. Ensaio SQL 47649276112: 19 PASS, 1 BLOCKED (ledger ausente da cópia); instalação temporária, rollback e baseline PASS, psql exit 0. SQL-PERF-20 reconciliado em leitura no PASSO 193.2.H; preservação também confirmada após instalação no PASSO 193.3. Não alterar o resultado original do workflow. Oito entradas atuais do ledger confirmadas no PASSO 200. Não foram efetuadas novas escritas. O rollback compensatório não foi ainda ensaiado.

Perfis são rótulos operacionais na conta partilhada, não credenciais individuais. Preservam UUID do dispositivo, autores legados, destinatários e permissões. RPC SECURITY INVOKER, RLS e rotas antigas compatíveis ao nível SQL ensaiado. As ações técnicas das mesas, conclusões automáticas e confirmações de leitura mantêm contratos originais. Validação real de clientes RC.3/RC.4, Realtime, Firebase e Android físico pendente. Os dois WARN (pg_net em public, proteção de passwords comprometidas desativada em TEST) e TD-001 mantêm-se, sem alteração.

Commit apenas develop e com aprovação explícita. CI/CD não deve executar migrações. Uma futura migração PROD exige candidato e guardas próprios; o histórico TEST não constitui script PROD.
