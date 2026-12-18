# =============================================================================
# 10_sintese.R — quadro síntese da 3ª versão (uma linha por modelo × inferência),
# manifesto de arquivos (SHA-256) e validações finais automáticas.
# Só lê resultados/; não estima nada.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R")
abrir_log("10_sintese")
E <- "S3_sintese"
R <- function(m, f) { p <- file.path(DIR_RES, m, f); if (file.exists(p)) fread(p) else { msg("AUSENTE: ", p); NULL } }
rel <- function(m, f) file.path("resultados", m, f)
L <- list()
add <- function(...) {
  a <- list(...); nm <- names(a); if (is.null(nm)) nm <- rep("", length(a)); out <- list()
  for (k in seq_along(a)) {
    if (nm[k] == "" && is.list(a[[k]])) { for (n in names(a[[k]])) out[n] <- list(a[[k]][[n]]) } else out[nm[k]] <- list(a[[k]])
  }
  out <- lapply(out, function(v) if (is.null(v) || length(v) == 0L) NA else v[1L])
  L[[length(L) + 1L]] <<- as.data.table(out)
}
SEM <- SEMENTE

# C1 (resumo_x): três inferências por modelo -----------------------------------------------------
c1_linhas <- function(d, modulo, estimando, desfecho, espec_col, amostra_col = NULL, origem, amostra_fixa = NULL) {
  if (is.null(d)) return(invisible())
  for (j in seq_len(nrow(d))) {
    z <- d[j]; esp <- z[[espec_col]]; am <- if (!is.null(amostra_col)) z[[amostra_col]] else amostra_fixa
    nu <- if ("uasgs_controle" %in% names(z)) z$eventos + z$uasgs_controle else NA
    base <- list(modulo = modulo, estimando = estimando, desfecho = if (is.function(desfecho)) desfecho(z) else desfecho, especificacao = esp,
                 amostra = am, N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = nu, N_CNPJs = z$G_if, G_efetivo = z$g_efetivo,
                 B = NA_integer_, seed = NA_integer_, status = "executado",
                 observacoes = sprintf("%d eventos (%d A→AF, %d AF→A); %d CNPJs tratados", z$eventos, z$eventos_in, z$eventos_out, z$cnpjs),
                 caminho_origem = origem)
    add(base, beta_lp = z$tau, ic_inf = z$ic_cr1_inf, ic_sup = z$ic_cr1_sup, p = z$p_cr1, metodo_inferencia = "CR1, cluster CNPJ da tratada")
    add(base, beta_lp = z$tau, ic_inf = z$ic_if_inf, ic_sup = z$ic_if_sup, p = z$p_if, metodo_inferencia = "função de influência, CNPJ de tratadas e controles")
    b2 <- base; b2$B <- z$B; b2$seed <- z$semente
    add(b2, beta_lp = z$tau, ic_inf = z$ic_boot_inf, ic_sup = z$ic_boot_sup, p = z$p_boot, metodo_inferencia = "bootstrap conjunto de CNPJs (percentil)")
  }
}
a1 <- R("01_reproducao", "a_C1_reestimado.csv")
if (!is.null(a1)) for (j in 1:3) { z <- a1[j]
  base <- list(modulo = "M1 reprodução", estimando = z$estimando, desfecho = "índice e (lp)", especificacao = "C1 da V2 reestimado (semente V2)", amostra = "158 eventos da V2",
               N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = z$G_uniao, G_efetivo = z$g_efetivo, status = "executado; reproduz V2",
               observacoes = sprintf("%d eventos", z$eventos), caminho_origem = rel("01_reproducao", "a_C1_reestimado.csv"))
  add(base, beta_lp = z$tau, ic_inf = z$ic_cr1_inf, ic_sup = z$ic_cr1_sup, p = z$p_cr1, metodo_inferencia = "CR1, cluster CNPJ da tratada", B = NA_integer_, seed = NA_integer_)
  add(base, beta_lp = z$tau, ic_inf = z$ic_boot_conj_inf, ic_sup = z$ic_boot_conj_sup, p = z$p_boot_conj, metodo_inferencia = "bootstrap conjunto de CNPJs (percentil)", B = 4999L, seed = SEMENTE_V2) }
bj <- R("01_reproducao", "b_BJS_reestimado.csv")
if (!is.null(bj)) add(modulo = "M1 reprodução", estimando = "τ_AF (BJS)", desfecho = "100 ln P (imputação produto×trimestre)", especificacao = "BJS com bootstrap que reestima a imputação",
                      amostra = "158 eventos da V2", N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = NA_integer_, G_efetivo = NA_real_,
                      beta_lp = bj$tau, ic_inf = bj$ic_perc_inf, ic_sup = bj$ic_perc_sup, p = bj$p_boot_conj, metodo_inferencia = "bootstrap de CNPJs com reestimação",
                      B = bj$B_valido, seed = SEMENTE_V2, status = "executado; reproduz V2", observacoes = "", caminho_origem = rel("01_reproducao", "b_BJS_reestimado.csv"))
aa <- R("01_reproducao", "c_A2_A5_reestimados.csv")
if (!is.null(aa)) for (j in seq_len(nrow(aa))) { z <- aa[j]
  add(modulo = "M1 reprodução", estimando = paste(z$espec, "(associação entre unidades)"), desfecho = if (z$espec == "A2") "100 ln P" else "índice e",
      especificacao = if (z$espec == "A2") "CNPJ×produto + produto×mês; FA, ln q, SRP, benefício, UF" else "UASG + produto×trimestre; ln q (cesta)",
      amostra = if (z$espec == "A2") "classes prioritárias, recorrência" else "cesta da V1", N_itens = z$N, N_compras = z$compras, N_UASGs = z$uasgs, N_CNPJs = z$G,
      G_efetivo = z$g_efetivo, beta_lp = z$beta, ic_inf = z$beta - qt(.975, z$G - 1) * z$ep_cr1, ic_sup = z$beta + qt(.975, z$G - 1) * z$ep_cr1, p = z$p_cr1,
      metodo_inferencia = sprintf("CR1 CNPJ (p escores %.4f)", z$p_escores), B = 9999L, seed = SEMENTE_V2, status = "executado; reproduz V2",
      observacoes = "associação, não o estimando do C1", caminho_origem = rel("01_reproducao", "c_A2_A5_reestimados.csv")) }

# M1.3 extremos; M3 índices; M4 seleção ----------------------------------------------------------
c1_linhas(R("02_fluxo_auditoria", "4_C1_com_sem_corte_extremos.csv"), "M1 extremos", "τ_AF", "índice e (variantes de corte)", "rotulo", NULL, rel("02_fluxo_auditoria", "4_C1_com_sem_corte_extremos.csv"), "ver especificação")
c1_linhas(R("04_mensuracao", "3_C1_indices_alternativos.csv"), "M3 mensuração", "τ_AF", function(z) z$indice, "rotulo", "amostra", rel("04_mensuracao", "3_C1_indices_alternativos.csv"))
c1_linhas(R("05_selecao", "2_efeito_troca_observabilidade.csv"), "M4 seleção", "efeito da troca sobre a observabilidade (p.p.)", function(z) z$desfecho, "rotulo", NULL,
          rel("05_selecao", "2_efeito_troca_observabilidade.csv"), "eventos e controles da V2")
c1_linhas(R("09_mecanismos", "1_composicao_desfechos.csv"), "M8 mecanismos", "efeito do AF / da troca sobre a composição", function(z) z$desfecho, "sentido", NULL,
          rel("09_mecanismos", "1_composicao_desfechos.csv"), "eventos e controles da V2")
# M5 ------------------------------------------------------------------------------------------------
i6 <- R("06_inferencia", "1_inferencias_lado_a_lado.csv")
if (!is.null(i6)) for (j in seq_len(nrow(i6))) { z <- i6[j]
  c1_linhas(z, "M5 inferência", z$rotulo, "índice e (lp)", "rotulo", NULL, rel("06_inferencia", "1_inferencias_lado_a_lado.csv"), "158 eventos da V2 (semente V3)")
  base <- list(modulo = "M5 inferência", estimando = z$rotulo, desfecho = "índice e (lp)", especificacao = z$rotulo, amostra = "158 eventos da V2",
               N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = NA_integer_, G_efetivo = z$g_efetivo, B = NA_integer_, seed = NA_integer_,
               status = "executado (sensibilidade)", caminho_origem = rel("06_inferencia", "1_inferencias_lado_a_lado.csv"))
  add(base, beta_lp = z$tau, ic_inf = z$tau - qt(.975, z$G_meses - 1) * z$ep_cr1_mes, ic_sup = z$tau + qt(.975, z$G_meses - 1) * z$ep_cr1_mes, p = z$p_cr1_mes,
      metodo_inferencia = "CR1 por mês do evento", observacoes = sprintf("%d meses", z$G_meses))
  add(base, beta_lp = z$tau, ic_inf = z$ic_duplo_inf, ic_sup = z$ic_duplo_sup, p = z$p_if_duplo, metodo_inferencia = "IF cluster duplo CNPJ × mês (CGM)",
      observacoes = "sensibilidade: poucos meses; V não negativa") }
cal <- R("06_inferencia", "4_calibracao_resumo.csv")
if (!is.null(cal)) for (j in seq_len(nrow(cal))) add(modulo = "M5 calibração", estimando = "taxa de rejeição a 5% com efeito verdadeiro 0 (eventos fictícios)", desfecho = "índice e",
  especificacao = cal$metodo[j], amostra = "pseudo-eventos com mesmos meses, sentidos e esferas", N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = NA_integer_,
  G_efetivo = NA_real_, beta_lp = 100 * cal$rejeicao_5pct[j], ic_inf = 100 * (cal$rejeicao_5pct[j] - 1.96 * cal$ep_monte_carlo[j]), ic_sup = 100 * (cal$rejeicao_5pct[j] + 1.96 * cal$ep_monte_carlo[j]),
  p = NA_real_, metodo_inferencia = "Monte Carlo", B = cal$replicas[j], seed = SEM + 5L, status = "executado", observacoes = "valor em % (não lp)", caminho_origem = rel("06_inferencia", "4_calibracao_resumo.csv"))
# M2 grade ---------------------------------------------------------------------------------------------
g <- R("03_amostra_fixa", "2_grade_amostra_produto_efeitos_fixos.csv")
if (!is.null(g)) for (j in seq_len(nrow(g))) { z <- g[j]
  add(modulo = "M2 amostra fixa", estimando = "associação AF × preço entre unidades (cesta)", desfecho = if (z$desfecho == "y") "100 ln P" else "índice e",
      especificacao = paste("produto:", z$produto, "| FE:", z$efeitos_fixos), amostra = z$amostra, N_itens = z$N_itens, N_compras = z$N_compras, N_UASGs = z$N_UASGs, N_CNPJs = z$N_CNPJs,
      G_efetivo = z$G_efetivo, beta_lp = z$beta_lp, ic_inf = z$ic_inf, ic_sup = z$ic_sup, p = z$p, metodo_inferencia = "CR1 CNPJ", B = NA_integer_, seed = NA_integer_,
      status = "executado", observacoes = sprintf("%.1f%% AF; %.1f%% das células com os dois modos", z$pct_AF, z$pct_celulas_com_os_dois_modos),
      caminho_origem = rel("03_amostra_fixa", "2_grade_amostra_produto_efeitos_fixos.csv")) }
# M6 placebos -------------------------------------------------------------------------------------------
pc <- R("07_placebos", "3_calibracao_estatistica_observada.csv")
if (!is.null(pc)) for (j in seq_len(nrow(pc))) { z <- pc[j]
  add(modulo = "M6 placebos", estimando = paste(z$espec, "— posição da estatística observada nos mundos placebo"), desfecho = "p empírico (diagnóstico)",
      especificacao = paste("desenho", z$desenho, "| estatística |t| (p por |β| nas observações)"), amostra = "mesma amostra do modelo", N_itens = NA_integer_, N_compras = NA_integer_,
      N_UASGs = NA_integer_, N_CNPJs = NA_integer_, G_efetivo = NA_real_, beta_lp = z$beta_obs, ic_inf = NA_real_, ic_sup = NA_real_, p = z$p_t,
      metodo_inferencia = "distribuição placebo (não é teste de aleatorização formal)", B = z$replicas, seed = SEM + if (z$desenho == "D1") 11L else 22L, status = "executado",
      observacoes = sprintf("p por |β| = %.4f (EP MC %.4f); EP MC do p(|t|) %.4f", z$p_beta, z$ep_mc_p_beta, z$ep_mc_p_t), caminho_origem = rel("07_placebos", "3_calibracao_estatistica_observada.csv")) }
tm <- R("07_placebos", "2_tamanho_por_metodo.csv")
if (!is.null(tm)) for (j in seq_len(nrow(tm))) for (mt in c("cr1", "escores", "duplo")) { z <- tm[j]
  add(modulo = "M6 placebos", estimando = paste(z$espec, "— taxa de rejeição a 5% nos placebos"), desfecho = "% de rejeição", especificacao = paste("desenho", z$desenho, "| método", mt),
      amostra = "mesma amostra do modelo", N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = NA_integer_, G_efetivo = z$g_mediano,
      beta_lp = 100 * z[[paste0("rej_", mt)]], ic_inf = 100 * (z[[paste0("rej_", mt)]] - 1.96 * z[[paste0("ep_mc_", mt)]]), ic_sup = 100 * (z[[paste0("rej_", mt)]] + 1.96 * z[[paste0("ep_mc_", mt)]]),
      p = NA_real_, metodo_inferencia = mt, B = z$replicas, seed = NA_integer_, status = "executado", observacoes = "valor em % (não lp); G_efetivo = mediana nas réplicas",
      caminho_origem = rel("07_placebos", "2_tamanho_por_metodo.csv")) }
# M7 ------------------------------------------------------------------------------------------------------
c1_linhas(R("08_tendencias", "3_falsificacoes_diagnosticos.csv"), "M7 diagnósticos", "falsificação (diagnóstico)", "índice e / eR", "rotulo", NULL, rel("08_tendencias", "3_falsificacoes_diagnosticos.csv"), "eventos da V2")
pf <- R("08_tendencias", "1_perfis_amostra_constante_bandas.csv")
if (!is.null(pf)) for (j in seq_len(nrow(pf))) { z <- pf[j]
  add(modulo = "M7 perfil", estimando = sprintf("efeito no trimestre ℓ = %d (base −1)", z$l), desfecho = "índice e", especificacao = paste(z$janela, "amostra constante"),
      amostra = sprintf("%d eventos com todos os ℓ", z$eventos), N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = NA_integer_, G_efetivo = NA_real_,
      beta_lp = z$theta, ic_inf = z$banda_inf, ic_sup = z$banda_sup, p = NA_real_, metodo_inferencia = "banda simultânea sup-t (bootstrap conjunto)", B = z$B, seed = SEM + 8L,
      status = "executado", observacoes = sprintf("IC pontual [%.2f; %.2f]", z$ic_pont_inf, z$ic_pont_sup), caminho_origem = rel("08_tendencias", "1_perfis_amostra_constante_bandas.csv")) }
hd <- R("08_tendencias", "2_honestdid_amostra_constante.csv")
if (!is.null(hd)) for (j in seq_len(nrow(hd))) { z <- hd[j]; if (is.na(z$lb)) next
  par <- if (!is.na(z$Mbar)) paste0("M̄ = ", z$Mbar) else if (!is.na(z$M)) paste0("M = ", z$M) else ""
  add(modulo = "M7 HonestDiD", estimando = "média dos efeitos pós (amostra constante)", desfecho = "índice e", especificacao = paste(z$janela, z$restricao, par), amostra = "amostra constante",
      N_itens = NA_integer_, N_compras = NA_integer_, N_UASGs = NA_integer_, N_CNPJs = NA_integer_, G_efetivo = NA_real_, beta_lp = z$alvo, ic_inf = z$lb, ic_sup = z$ub, p = NA_real_,
      metodo_inferencia = "IC robusto de Rambachan–Roth", B = 4999L, seed = SEM + 8L, status = "executado", observacoes = "", caminho_origem = rel("08_tendencias", "2_honestdid_amostra_constante.csv")) }

q <- rbindlist(L, fill = TRUE)
setcolorder(q, c("modulo", "estimando", "desfecho", "especificacao", "amostra", "N_itens", "N_compras", "N_UASGs", "N_CNPJs", "G_efetivo", "beta_lp", "ic_inf", "ic_sup", "p",
                 "metodo_inferencia", "B", "seed", "status", "observacoes", "caminho_origem"))
salvar_csv(q, E, "quadro_sintese_v3")

# validações (a), (b), (e), (f) ----------------------------------------------------------------------
v <- list()
v$b_todas_linhas_com_origem <- all(nzchar(q$caminho_origem))
v$a_origens_existem <- all(file.exists(file.path(RAIZ, unique(q$caminho_origem))))
fl <- R("02_fluxo_auditoria", "1_conferencia_fluxo_monotonico.csv"); v$e_fluxo_fecha <- !is.null(fl) && all(fl$monotonico)
fx <- g[startsWith(amostra, "FIXA") & !grepl("∩", amostra) & desfecho == "y"]; v$f_amostra_fixa_mesmo_N <- uniqueN(fx$N_itens) == 1L
v$c_figuras_existem <- all(file.exists(file.path(DIR_FIG, c("m5_leave_one_cnpj_out.png", "m5_leave_one_evento_out.png", "m5_pesos_eventos.png", "m6_placebos_t.png", "m7_perfis_bandas.png"))))
salvar_json(v, E, "validacoes_automaticas")
msg("validações: ", paste(names(v), unlist(v), collapse = "; "))

# validação (a) nos documentos: todo caminho citado entre crases existe ---------------------------------
docs <- c("relatorio_final_v3.md", "parecer_de_auditoria_v3.md", "resumo_para_artigo.md", "tabelas_para_artigo.md", "LEIA-ME_v3.md")
todos_res <- list.files(RAIZ, recursive = TRUE)
vd <- rbindlist(lapply(docs[file.exists(file.path(RAIZ, docs))], function(d) {
  tx <- readLines(file.path(RAIZ, d), encoding = "UTF-8", warn = FALSE)
  tk <- unique(unlist(regmatches(tx, gregexpr("`[^`]+`", tx))))
  tk <- gsub("`", "", tk)
  tk <- tk[!grepl("<|^manifesto_arquivos\\.csv$", tk)]  # modelo genérico; manifesto é gravado logo abaixo
  tk <- tk[grepl("(/|\\\\)|\\.(csv|json|png|md|R|rds|txt|cmd)$", tk) & !grepl("[ =]", tk)]
  if (!length(tk)) return(NULL)
  data.table(documento = d, citado = tk, existe = vapply(tk, function(x) {
    x2 <- gsub("\\\\", "/", x)
    if (grepl("^[A-Za-z]:", x2)) return(length(Sys.glob(x2)) > 0 || dir.exists(x2))
    cand <- c(file.path(RAIZ, x2), file.path(DIR_RES, x2), file.path(DIR_FIG, sub("^figuras/", "", x2)), file.path(RAIZ, "R", x2))
    if (any(file.exists(cand)) || any(lengths(lapply(cand, Sys.glob)) > 0)) return(TRUE)
    if (!grepl("/", x2)) { pat <- glob2rx(x2); return(any(grepl(pat, basename(todos_res)))) }
    FALSE
  }, TRUE))
}))
salvar_csv(vd, E, "validacao_documentos")
v$a_documentos_sem_arquivo_ausente <- all(vd$existe)
if (!all(vd$existe)) msg("CITADOS AUSENTES: ", paste(vd[existe == FALSE, paste(documento, citado, sep = ": ")], collapse = " | "))
salvar_json(v, E, "validacoes_automaticas")

# manifesto -------------------------------------------------------------------------------------------
fs <- list.files(RAIZ, recursive = TRUE, full.names = TRUE)
fs <- fs[!grepl("/trabalho/", fs)]
man <- data.table(arquivo = sub(paste0(RAIZ, "/"), "", fs), bytes = file.size(fs), mtime = format(file.mtime(fs)),
                  sha256 = vapply(fs, function(f) tryCatch(digest::digest(file = f, algo = "sha256"),
                                                     error = function(e) "em uso durante esta execução (log aberto)"), ""))
fwrite(man, file.path(RAIZ, "manifesto_arquivos.csv"), bom = TRUE)
msg("manifesto: ", nrow(man), " arquivos")
fechar_log()
if (!all(unlist(v))) quit(status = 1L)
