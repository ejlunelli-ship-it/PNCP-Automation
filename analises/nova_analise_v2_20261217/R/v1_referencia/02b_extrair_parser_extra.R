# =============================================================================
# 02b_extrair_parser_extra.R — colunas adicionais do parser para o D3
#   melhor_lance_modo_aberto_outro_fornecedor (marca C: lance aberto isolado)
#   valor_estimado_total
# Grava trabalho/parser_extra.fst (chave parser_rowid). Somente leitura do banco.
# =============================================================================
source("R/00_config.R")
abrir_log("02b_extrair_parser_extra")
imp <- impressao_banco()
con <- conectar()
x <- as.data.table(dbGetQuery(con, "select parser_rowid, melhor_lance_modo_aberto_outro_fornecedor, valor_estimado_total
                                    from extracao_parser"))
dbDisconnect(con)
conferir_impressao(imp)
salvar_trab(x, "parser_extra")
fechar_log()
