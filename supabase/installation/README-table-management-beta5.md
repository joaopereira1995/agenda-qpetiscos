# Beta 5 / v0.12.0 / Build 952

SQL rev.1 já instalado no Supabase TEST no PASSO 161. **Não repetir a instalação no TEST.** A reconciliação `20261204081054_table_management_beta5_reconciliation.sql` é uma asserção do estado instalado, não uma instalação. Não executar `db push` numa base sem a fundação e a instalação correspondentes. A identidade e isolamento TEST são verificados pelo operador autorizado antes de qualquer operação. PROD é exclusivamente do proprietário e requer procedimento e baseline próprios aprovados.

- Pré-validação: `validation/20261204_table_management_beta5_precheck.sql` (somente antes de instalar).
- Instalação: `installation/20261204_table_management_beta5.sql`, SHA-256 `c8754d3f286bc1b249999ba2cffe9d6725379465379f61ee94a171dee53c9be8`. Preserva o comentário histórico para manter hash idêntico ao SQL ensaiado e aplicado.
- Pós-validação: `validation/20261204_table_management_beta5.sql`.
- Reversão: `rollback/20261204_table_management_beta5.sql`, **apenas antes de utilização**, com autorização e backup. Recusa execução se existirem dados ou reservas ligadas. Não eliminar dados para forçar rollback.
- Ensaios sintéticos: pacote SQL definitivo do PASSO 161, não executar sem isolamento de notificações e rollback obrigatório.

RPCs: `qp_b5_read` (não materializa), `qp_b5_init` (cria planta original e liga números legados válidos), `qp_b5_save` (snapshot dos nove componentes, revisão esperada e ação). RLS e escrita indireta por RPC mantidas. `table_group_id` é identidade da mesa; `table_number` continua sincronizado para clientes e widgets. Realtime de `table_layouts` é invalidação, seguido de nova leitura integral. `table_occupancy` fica reservado à Beta 6.

Antes de publicação: verificar acesso Data API do schema privado, estratégia de backup que inclua `qp_tables_b5_private` (ou recuperação equivalente documentada e ensaiada), compatibilidade de clientes antigos, Realtime entre dispositivos, concorrência real, notificações, backup/restauro e testes Android. Não incluir segredos. Grupos referenciados por reservas concluídas/eliminadas também são protegidos no servidor.
