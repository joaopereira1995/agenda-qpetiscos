# BUG-B6-001 | Beta 6.1 | Build 954 | SQL rev.1 candidato

**SQL rev.1 instalado no TEST; cliente não publicado.** Base develop `2cdb6437c9cd9d17d47d8cccda43afdc4c8e2ade`, SQL Beta 6 instalado e reconciliado em `20261204123509`. Preservar os dados e manter o cron Beta 6 ausente até autorização independente. PROD não consultado nem alterado.

## Contrato
- O snapshot operacional `qp_b6_read` distingue reservas pendentes não eliminadas e ocupações ativas. Apenas estas mesas são protegidas (incluindo reposição); concluídas e eliminadas com ausência de ocupação ativa não congelam a geometria.
- Manter o protocolo `qp_b5_save`, o bloqueio por conta e a revisão, a validação de nove componentes, geometria e numeração. Não fazer retry automático de conflitos.
- Se uma junção elimina um grupo, guardar a identidade UUID, layout, data de retirada e snapshot integral da última composição/numeração na própria tabela `table_groups`. O número operacional fica NULL. O UUID retirado nunca pode ser reutilizado; os nove componentes continuam exclusivamente em grupos ativos. As referências FK das reservas e ocupações sobrevivem. Não apagar linhas de grupos. A leitura `qp_b5_read` exclui retirados. O arquivo mantém-se no schema já incluído nos backups TEST.
- Enquanto um grupo permanece operacional, a renumeração da sua associação conserva a regra aprovada em Beta 5 (UUID estável, número atualizado). Os snapshots originais de ocupação e as entradas anteriores de histórico mantêm-se. Quando o grupo é retirado, as linhas de eventos associadas não são alteradas pela junção, nem a ocupação histórica. A geometria anterior de grupos que permanecem é registada no histórico de layouts existente.
- Nova reserva, nova atribuição, reabertura ou restauro pendente nunca pode apontar a um UUID retirado. Uma reserva histórica concluída pode manter a associação e editar notas; pode escolher explicitamente uma mesa atual quando o serviço está aberto. A reabertura/restauro que reative uma reserva pendente exige mesa válida ou associação nula. O cliente apresenta uma confirmação centrada e só após aceitação tenta novamente sem mesa (`table_number` e `table_group_id` nulos) com compare-and-swap sobre `updated_at` e associação anterior; cancelar não altera o evento. O histórico do evento conserva a associação anterior. Esta regra é uma decisão técnica proposta neste PASSO, sujeita à validação do proprietário.
- Não gerar ocupação retroativa, não alterar horários, manter widgets, Realtime, filas de notificações, estados de serviço e quatro temas. Os clientes antigos continuam sem poder criar associações inválidas; o cliente Beta 6 anterior continuará a bloquear visualmente mesas históricas até ser atualizado.

## Sequência
1. Nova salvaguarda TEST, que inclui public e qp_tables_b5_private. Confirmar identidade do projeto e integridade do artefacto.
2. Pré-validação somente leitura, ensaio combinado `QA/50-trial-beta61-rollback.sql` numa só transação; rollback obrigatório, confirmar fingerprints antes/depois, nenhum resíduo sintético e trigger de notificações ativo. O script de teste usa relógio simulado apenas dentro da transação. Não executar o cron.
3. Se GO, instalar somente a migração de instalação exata, validar em leitura, testar isoladamente, reconciliar histórico sem reaplicar. Criar uma migração de reconciliação com hashes pós-instalação reais; não inventar o timestamp agora.
4. Auditar o candidato integral; autorização explícita de commit develop atómico, compilação DEV 954, validação em Android/Web. Só depois retomar a preparação/ativação do cron.
5. Rollback estrutural específico de B6.1 permitido apenas sem qualquer grupo retirado e com cron ausente. Caso contrário, recuperação forward/restauro isolado autorizado; nunca apagar histórico para forçar rollback. Rollback B6 original continua proibido após uso.

## Evidência e limitações
131 verificações browser (98 de regressão + 33 específicas), com backend simulado e ligações externas bloqueadas. Os onze anchors SQL coincidem com o schema instalado em TEST; não equivalem a execução PostgreSQL. PASSO 177.3: rev.0 falhou na compilação PL/pgSQL (42601, condição CASE sem parênteses); rev.1 corrigida passou 20/20 assertions sintéticas e rejeições previstas. Rollback transacional confirmado: 9/9 hashes de dados e 9/9 hashes de funções coincidentes, 0 resíduos QA, cron ausente. No PASSO 177.3 ainda não estava instalado. Estado atualizado no PASSO 177.4 abaixo. APK, Data API, Realtime, concorrência simultânea e cron reais pendentes. GO para instalação SQL TEST após autorização explícita e nova pré-verificação; não equivale a GO de publicação.

SHA-256 da instalação rev.1: `3722b3313b1c93da32a1ffec672681b50f15e1af6c7995db7cfb96f590d8f9e8`.


# PASSO 177.4 | SQL rev.1 instalado definitivamente no TEST

Data: 04/12/2026. Supabase TEST agenda-qpetiscos-test (ooctwbyhlpifmldcbvzi). Backup pré-instalação run 47363756418, artefacto 15856482069.

- Instalação rev.1 exata, 8964 bytes, SHA-256 3722b3313b1c93da32a1ffec672681b50f15e1af6c7995db7cfb96f590d8f9e8. Executada uma vez, BEGIN/COMMIT; não reaplicar. Cabeçalho histórico do SQL preservado para garantir os bytes exatos.
- Antes de instalar: ensaio instalação + rollback estrutural em transação única com ROLLBACK obrigatório. Cinco hashes originais repostos, schema original restaurado, ACL e RLS confirmadas, nove hashes dos dados intactos. SHA-256 do rollback 6983f0cfdbb063a1df7cc10d3918bc16fa57e2fda2dbcb23f89d1cd06d8e5735.
- Após instalar: 9/9 hashes dos dados coincidentes, comparando table_groups sem as duas novas colunas nulas. 112 eventos, 14 dispositivos, 9 unidades, 15 grupos ativos, 18 componentes em duas plantas, 315 entradas histórico eventos, 32 histórico mesas, uma ocupação histórica. 0 grupos retirados, 0 inconsistências de geometria/associação nos checks executados.
- Cinco funções alteradas e respetivas definições originais arquivadas, seis tabelas RLS protegidas, arquivo privado sem leitura anon/authenticated, três triggers B6 ativos, publication devices/events/table_layouts preservada.
- Teste sintético pós-instalação com relógio real: proteção pendente/ocupada, ocupação, libertação, junção como origem, snapshot histórico e reserva/ocupação imutáveis, rejeição de reabertura ambígua, reabertura explicitamente sem mesa e histórico preservado: PASS, ROLLBACK. Zero resíduos QA em eventos, dispositivos e fila de notificações. Trigger de notificações O. Não alterou relógio B6.
- Reconciliação 20261204154338_table_management_beta61_reconciliation, 1 statement, MD5 exato 1aa8b582e77ca9c31a1d4d4d529da8b7 (sem newline final), apenas assertions dos hashes, arquivo, ACL, schema e cron, não reaplica instalação. Histórico contém seis migrações.
- Advisors antes/depois: 3 avisos de segurança (rls_enabled_no_policy, extension_in_public, auth_leaked_password_protection) e 3 categorias de performance (unindexed_foreign_keys, auth_rls_initplan, unused_index), sem aumento no resultado apresentado. Avisos preexistentes, não resolvidos nesta etapa.
- develop 2cdb6437c9cd9d17d47d8cccda43afdc4c8e2ade e main 1da75bc98715998c86a84700ea0922de244a50db intactas. Cron B6 ausente, dois jobs anteriores ativos. PROD não consultado nem alterado.

Pendente: auditoria pré-commit do candidato, publicação DEV 954, QA real Android/Web, Data API, Realtime, concorrência simultânea, restauro efetivo e cron. A interface publicada 953 ainda contém o bloqueio visual; evitar editar reservas/mesas TEST até atualizar o cliente. Rollback estrutural B6.1 só permitido se não houver grupos retirados e cron ausente, conforme script. Rollback B6 original não permitido após utilização. Se houver grupos retirados, recuperação forward/restauro isolado autorizado. Não usar db push em PROD.
