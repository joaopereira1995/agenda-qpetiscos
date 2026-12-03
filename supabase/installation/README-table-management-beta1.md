# Mesas | Beta 1, build 947

TEST: estrutura rev.2 e oito indices aplicados em duas transacoes. Reconciliacao registada em 03/12/2026, versao `20261203142654`, nome `table_management_beta1_reconciliation`. Nao repetir a instalacao em TEST. A migracao registada verifica a estrutura; nao cria tabelas.

A instalacao original consolidada fica em `supabase/installation`, fora das migracoes automaticas, para preservar o historico real e impedir repeticao em TEST. Numa base nova, a instalacao manual autorizada e a validacao devem preceder a reconciliacao; este pacote nao constitui uma cadeia de migracoes automatica para uma base vazia. Nao usar `db push` para este ciclo. A reconciliacao de historicos antigos nao faz parte desta entrega.

PROD: apenas o proprietario, apos autorizacao de publicacao e salvaguarda, pode executar a instalacao e validacao. Rollback destrutivo apenas mediante autorizacao e sem dados do modulo; ainda nao testado. Nao executar estes ficheiros durante a copia local.

Sem inicializacao, RPC, Realtime adicional ou ocupacao funcional. Fronteira jantar 15:00; encerramento 22:00 ainda nao implementado. Validacao SQL: consultas de catalogo e matrizes de privilegios; inspecionar todos os resultados, nao apenas a ultima consulta. A verificacao de associacoes incompatíveis deve devolver zero linhas; indices validos e prontos, RLS ativa, apenas SELECT para authenticated, nenhum acesso anon. A instalacao e o rollback preservam a coluna anterior table_number.
