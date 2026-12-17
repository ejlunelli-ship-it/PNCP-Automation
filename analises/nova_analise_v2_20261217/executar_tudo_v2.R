# =============================================================================
# executar_tudo_v2.R — roda a 2ª versão na ordem certa, cada módulo num
# processo R separado (memória de 8 GB), com log em logs/executar_tudo_v2.log.
#   Rscript executar_tudo_v2.R          # tudo
#   Rscript executar_tudo_v2.R P1 P5    # só os módulos indicados (prefixos)
# Pré-requisito: a 1ª versão (D:/nova analise) com trabalho/ completo.
# Tempos medidos em 17/12/2026 (8 GB): X1 104 min; X2 6; P1 26; P2 45; P3 25; P4 13; P5 ~5; P6 1; P7 86; P8 52 (B=499); P9 7.
# Em máquina de 8 GB, rode fora do Claude Code (rodar_fila_v2.cmd) para o processo não ser encerrado por pressão de memória.
# =============================================================================
setwd("D:/nova analise segunda versao")
ETAPAS <- c("X1_extrair_lances_licitantes", "X2_extrair_descricoes_pdf", "P1_C1_diagnosticos", "P2_validacao_inferencia", "P2b_calibracao_placebo",
            "P3_validacao_dcdh_sdid", "P4_cesta_auditoria", "P5_endogeneidade_troca", "P6_duracao_aleatoria",
            "P7_heterogeneidade_formal", "P8_A1_bootstrap_referencia", "P9_fornecedores_redes", "S2_sintese")
arg <- commandArgs(TRUE)
if (length(arg)) ETAPAS <- unlist(lapply(arg, function(a) ETAPAS[startsWith(ETAPAS, a)]))   # na ordem dos argumentos
rscript <- file.path(R.home("bin"), "Rscript")
log <- "logs/executar_tudo_v2.log"
for (e in ETAPAS) {
  t0 <- Sys.time()
  saida <- file.path("logs", paste0(e, "_saida.txt"))
  cod <- system2(rscript, file.path("R", paste0(e, ".R")), stdout = saida, stderr = saida)
  cat(sprintf("%s  %-32s código %s  %.1f min\n", format(Sys.time()), e, cod, as.numeric(difftime(Sys.time(), t0, units = "mins"))),
      file = log, append = TRUE)
  if (!identical(as.integer(cod), 0L)) cat("falhou: ", e, " (segue para o próximo)\n", file = log, append = TRUE)
}
