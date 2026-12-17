# =============================================================================
# 01_perfil_banco.R — perfil leve do pncp_v3.db antes de qualquer estimação
#
# O banco está num HD externo (USB): uma varredura completa das tabelas grandes
# (itens, licitantes_parser, lances_parser) leva dezenas de minutos. Por isso
# este perfil lê só as tabelas pequenas e os metadados da integração. O perfil
# dos itens (CATMAT por mês, situação, cobertura do parser) é feito em
# 03_preparar.R a partir dos arquivos extraídos.
# Saída: resultados/01_perfil_banco/*.csv
# =============================================================================
source("R/00_config.R")
abrir_log("01_perfil_banco")
imp <- impressao_banco(); msg("banco: ", toJSON(imp, auto_unbox = TRUE))
con <- conectar()
E <- "01_perfil_banco"
q <- function(sql) { t0 <- Sys.time(); r <- as.data.table(dbGetQuery(con, sql))
  msg(sprintf("consulta em %.1f s: %s", as.numeric(difftime(Sys.time(), t0, units = "secs")),
              substr(gsub("\\s+", " ", sql), 1, 110))); r }

salvar_csv(q("select chave, valor from integracao_metadados"), E, "integracao_metadados")
salvar_csv(q("select * from coleta_pncp_meses order by mes"), E, "coleta_pncp_meses")
salvar_csv(q("select fonte, modalidade_nome, modo_disputa, substr(data_publicacao,1,4) ano,
                     count(*) compras, sum(id_compra is not null) com_id_compra,
                     sum(uasg is not null) com_uasg, sum(srp = 1) srp
              from compras group by 1,2,3,4 order by 1,2,3,4"), E, "compras_fonte_modo_ano")
salvar_csv(q("select fonte, substr(data_publicacao,1,7) mes, modo_disputa, count(*) compras
              from compras group by 1,2,3 order by 1,2,3"), E, "compras_fonte_mes_modo")
salvar_csv(q("select fonte, coalesce(usuario_nome,'(vazio)') plataforma, count(*) compras
              from compras group by 1,2 order by 3 desc"), E, "compras_plataforma")

dbDisconnect(con)
conferir_impressao(imp)
fechar_log()
