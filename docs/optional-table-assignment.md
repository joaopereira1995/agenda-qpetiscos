# Atribuição de Mesa — v0.10.13 (build 939)

Referência visual: protótipo V4 aprovado. Campo opcional exclusivamente para reservas; seletor igual ao número de pessoas, abaixo de Notas e acima de Lembrete. Valor inicial vazio, teclado numérico e botões −/+; intervalo técnico 1–9999, igual ao seletor existente. Uma única mesa, sem lista de mesas, pesquisa, prevenção de conflitos ou alteração do conteúdo de notificações. A Agenda, Serviço, Eventos, detalhes e widget Android mostram o número centrado no ícone de mesa, oculto quando não atribuído.

Migração aditiva: `supabase/migrations/20261128_optional_table_assignment.sql`; validação e reversão segura nas pastas respetivas. Executar primeiro em TEST; PROD exclusivamente pelo proprietário após precheck, backup e autorização.

## Validação pendente
- Web em 320/360/390 px e 1400×876, quatro temas, sem overflow.
- Criação/edição, teclado, +/- e remoção do número, rascunho após minimizar, troca de tipo e reserva sem mesa.
- Agenda, Serviço e Eventos, sincronização entre dois dispositivos e widget em três temas; teste Android nativo.
- Clientes v0.10.12 continuam a editar e converter reservas, sem perda de dados nem alteração do conteúdo de notificações.
- Confirmar compilação Android, ícone gerado e TEST isolado. Não publicar PROD nesta entrega.
