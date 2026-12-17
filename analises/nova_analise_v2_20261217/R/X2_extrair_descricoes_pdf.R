# =============================================================================
# X2_extrair_descricoes_pdf.R — segunda leitura nova do banco na 2ª versão.
# Lê extracao_parser.descricao_item (descrição DETALHADA do item no PDF do
# relatório da compra), ligada a parser_rowid, para auditar a homogeneidade da
# cesta (P4). A 1ª versão só tinha a descrição resumida do catálogo, que é o
# nome do PDM. Nenhum preço é lido. Banco só leitura, impressão digital
# conferida antes e depois.
# =============================================================================
source("R/00_config.R")
abrir_log("X2_extrair_descricoes_pdf")
antes <- impressao_banco()
con <- conectar()
rs <- dbSendQuery(con, "SELECT parser_rowid, descricao_item FROM extracao_parser")
partes <- list()
repeat { d <- as.data.table(dbFetch(rs, n = 1000000L)); if (!nrow(d)) break; partes[[length(partes) + 1L]] <- d }
dbClearResult(rs); dbDisconnect(con)
conferir_impressao(antes)
x <- rbindlist(partes)
msg("descrições: ", nrow(x), "; com texto: ", sum(!is.na(x$descricao_item) & nchar(x$descricao_item) > 0))
salvar_trab(x, "descricoes_pdf")
fechar_log()
