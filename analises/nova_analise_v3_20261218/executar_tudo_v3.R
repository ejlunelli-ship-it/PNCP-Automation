# =============================================================================
# executar_tudo_v3.R — roda a 3ª versão, cada módulo num processo R separado.
#   Rscript executar_tudo_v3.R            # todos, na ordem
#   Rscript executar_tudo_v3.R 03 05      # só os indicados (prefixos), na ordem dada
# Falha crítica no preflight (código 2) interrompe a fila; nos demais módulos a
# falha é registrada e a fila segue. Saída com código ≠ 0 se algum módulo falhou.
# =============================================================================
setwd("D:/nova analise terceira versao")
ETAPAS <- sub("\\.R$", "", sort(list.files("R", "^[0-9]{2}[a-z]?_.*\\.R$")))
ETAPAS <- ETAPAS[!startsWith(ETAPAS, "00_") | ETAPAS == "00_preflight"]
arg <- commandArgs(TRUE)
if (length(arg)) ETAPAS <- unlist(lapply(arg, function(a) ETAPAS[startsWith(ETAPAS, a)]))
rscript <- file.path(R.home("bin"), "Rscript")
log <- "logs/executar_tudo_v3.log"
falhas <- 0L
for (e in ETAPAS) {
  t0 <- Sys.time()
  saida <- file.path("logs", paste0(e, "_saida.txt"))
  cod <- system2(rscript, file.path("R", paste0(e, ".R")), stdout = saida, stderr = saida)
  cat(sprintf("%s  %-34s código %s  %.1f min\n", format(Sys.time()), e, cod, as.numeric(difftime(Sys.time(), t0, units = "mins"))),
      file = log, append = TRUE)
  if (!identical(as.integer(cod), 0L)) {
    falhas <- falhas + 1L
    cat("falhou: ", e, "\n", file = log, append = TRUE)
    if (e == "00_preflight") { cat("preflight com falha crítica: fila interrompida\n", file = log, append = TRUE); break }
  }
}
quit(status = if (falhas) 1L else 0L)
