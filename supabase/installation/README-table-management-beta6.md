# Beta 6 · Build 953 · SQL rev.0

PASSO 173: instalado no Supabase TEST e validado; reconciliação `20261204123509`, somente assertions. Não reaplicar. O ficheiro de instalação mantém os bytes exatos do candidato e a nota histórica NÃO EXECUTADO; o estado atual é INSTALADO em TEST. Nunca executar db push para PROD.

- SQL instalação SHA-256 `74361d86bb3384fcf4986c660d797b9d43cb29a4bb233be003e54a89a9458398`.
- Backup TEST PASSO 171, run `47331166668`. Cron Beta 6 ainda não ativado; `activate_cron_TEST.sql` requer autorização independente. `stop_cron_TEST.sql` é recuperação explícita, não rotina.
- Realtime usa events e table_layouts; `qp_b6_read` é leitura, `qp_b6_release` exige revisão, grupo e ocupação esperados. Agenda/Serviço/widgets mantêm PATCH de eventos, transições no servidor.
- Layout e ocupações antigas não são apagados; não gerar ocupações retroativas. Reserva associada de serviço encerrado pode ser consultada e editada sem nova associação; o servidor continua a validar.
- Rollback estrutural só antes de utilização B6, sem ocupações ou fechos, cron ausente. Após uso, recuperação forward ou restauro isolado aprovado.
- PROD: não executado. Auditoria de coexistência de clientes, backup e restauro isolado, cron e Data API real são pré-requisitos para Stable.

# PASSO 173 | Beta 6, Build 953

**SQL rev.0 instalado definitivamente no Supabase TEST** (agenda-qpetiscos-test, ref ooctwbyhlpifmldcbvzi). Instalação por transação BEGIN/COMMIT com os bytes exatos do candidato 10 (28 371 bytes, SHA-256 74361d86bb3384fcf4986c660d797b9d43cb29a4bb233be003e54a89a9458398). Não reaplicar. A indicação original NÃO EXECUTADO no ficheiro 10 é preservada para garantir integridade; esta nota substitui esse estado histórico.

- Backup pré-instalação PASSO 171, run 47331166668, artefacto 15837914174.
- 6/6 digests de dados antes/depois iguais. 2 plantas, 1 reserva associada por UUID, 0 ocupações, 0 plantas encerradas. 0 resíduos QA em eventos, dispositivos e fila de notificações.
- 2 RPC públicas B6 invoker autenticadas, 9 helpers privados (só b6_release concedido a authenticated), 3 triggers novos ativos. 6 tabelas RLS SELECT owner, sem escrita direta authenticated/anon. Arquivo das duas funções B5 alteradas preservado e não legível pelo cliente; restantes sete hashes base iguais. 20 hashes de funções confirmados pela reconciliação.
- Publicação Realtime mantém devices/events/table_layouts. Trigger qp_wake_notification_worker ativo O. Cron B6 ausente; dois jobs anteriores ativos e inalterados. Relógio real b6_now hash e2d25e15fcb990f5cb244b873c5d3042.
- Teste pós-instalação 54: leitura inicial, ocupação/standby, substituição, reabertura, rejeição de revisão antiga, libertação manual PASS; ROLLBACK e verificação independente PASS. Não executado cron global.
- Histórico 20261204123509_table_management_beta6_reconciliation, 1 statement, MD5 exato abf09ac49ab69a962b2694e7cc355fa8; apenas assertions, sem reinstalação.
- Advisors antes/depois: mesmas três categorias security (rls_enabled_no_policy, extension_in_public, auth_leaked_password_protection) e três performance (unindexed_foreign_keys, auth_rls_initplan, unused_index). Contagem por categoria, não prova de ausência de todos os problemas.
- Git develop 77d8e71c78a401934b4fe0399134fa8224c78a40 e main 1da75bc98715998c86a84700ea0922de244a50db intactas. Nenhuma operação Supabase PROD.

## Pendente
Não ativar cron antes de autorização e validação integrada. Durante a transição, evitar concluir ou alterar reservas TEST através da UI B5: os triggers B6 já estão ativos. Exposição efetiva Data API (configuração pgrst.db_schemas não retornada), Realtime e concorrência real, execução cron, restauro isolado pendentes. Não confundir backup com restauro. Rollback estrutural só antes de utilização B6, conforme 40. A migração de reconciliação é específica do TEST, não usar db push ou reaplicar em PROD. Próximo passo implementação Web/Android sem commit, preservando versão PROD.
