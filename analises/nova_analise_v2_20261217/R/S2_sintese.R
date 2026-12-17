# =============================================================================
# S2_sintese.R — quadro síntese da 2ª versão: uma linha por resultado-chave, com
# estimativa, intervalo, p e a leitura cautelosa. Só lê resultados/; não estima nada.
# Saída: resultados/S2_sintese/quadro_sintese_v2.csv
# =============================================================================
source("D:/nova analise segunda versao/R/00_config.R")
abrir_log("S2_sintese")
E <- "S2_sintese"
R <- function(m, f) { p <- file.path(DIR_RES, m, f); if (file.exists(p)) fread(p) else { msg("ausente: ", p); NULL } }
J <- function(m, f) { p <- file.path(DIR_RES, m, f); if (file.exists(p)) jsonlite::fromJSON(p) else NULL }
linhas <- list()
add <- function(modulo, analise, est, inf = NA, sup = NA, p = NA, unidade = "", obs = "")
  linhas[[length(linhas) + 1L]] <<- data.table(modulo, analise, estimativa = est, ic_inf = inf, ic_sup = sup, p, unidade, observacao = obs)

# P1 — C1
a <- R("P1_C1_diagnosticos", "A_estimativas_inferencias.csv")
if (!is.null(a)) for (k in seq_len(nrow(a))) {
  x <- a[k]
  add("P1", paste0(x$rotulo, " — CR1 (CNPJ tratado)"), x$tau, x$ic_cr1_inf, x$ic_cr1_sup, x$p_cr1, "lp", sprintf("%d eventos, G* %.1f", x$eventos, x$g_efetivo))
  add("P1", paste0(x$rotulo, " — IF (CNPJ tratadas + controles)"), x$tau, x$ic_if_inf, x$ic_if_sup, x$p_if_cnpj, "lp", sprintf("G união %d", x$G_uniao))
  add("P1", paste0(x$rotulo, " — bootstrap conjunto"), x$tau, x$ic_boot_conj_inf, x$ic_boot_conj_sup, x$p_boot_conj, "lp", "reamostra CNPJ tratados e controles juntos")
}
f <- R("P1_C1_diagnosticos", "C_falsificacoes_diagnosticos.csv")
if (!is.null(f)) for (k in seq_len(nrow(f))) { x <- f[k]
  add("P1", x$rotulo, x$tau, x$ic_boot_conj_inf, x$ic_boot_conj_sup, x$p_boot_conj, "lp",
      if ("mde_80" %in% names(x) && !is.na(x$mde_80)) sprintf("diagnóstico, não regra de aprovação; MDE 80%% = %.1f", x$mde_80) else "diagnóstico") }
h <- R("P1_C1_diagnosticos", "E_honestdid_W6_W12.csv")
if (!is.null(h)) for (k in which(h$method == "Original" | (h$restricao == "Delta^RM" & h$Mbar %in% c(0.5, 1)))) { x <- h[k]
  add("P1", sprintf("HonestDiD %s, %s%s", x$janela, x$restricao, if (is.na(x$Mbar)) "" else paste0(" Mbar=", x$Mbar)), NA, x$lb, x$ub, NA, "lp", "IC robusto a violações de tendências paralelas") }
b <- R("P1_C1_diagnosticos", "F_bjs_bootstrap_imputacao.csv")
if (!is.null(b)) add("P1", b$rotulo, b$tau, b$ic_perc_inf, b$ic_perc_sup, b$p_boot_conj, "lp", sprintf("%d réplicas", b$B_valido))
cal <- R("P1_C1_diagnosticos", "H_calibracao_resumo.csv")
if (!is.null(cal)) add("P1", "Calibração por eventos fictícios: rejeição a 5% (bootstrap conjunto)", 100 * cal$rejeicao_boot_conj, NA, NA, NA, "%",
                       sprintf("%d réplicas; cobertura %.1f%%; EP Monte Carlo %.1f p.p.", cal$replicas, 100 * cal$cobertura_ic_boot_conj, 100 * cal$ep_monte_carlo_rejeicao))

# P2 — painéis A2/A5
w <- R("P2_validacao_inferencia", "1_wcr_classico_vs_escores.csv")
cp <- R("P2_validacao_inferencia", "3_calibracao_pelos_placebos.csv")
if (!is.null(w)) for (k in seq_len(nrow(w))) { x <- w[k]
  add("P2", paste0(x$espec, " — WCR clássico com reestimação"), x$beta, x$beta - 1.96 * x$ep_cr1, x$beta + 1.96 * x$ep_cr1, x$p_wcr_classico, "lp", "IC: CR1 nominal")
  if (!is.null(cp)) for (d in cp[espec == x$espec, unique(desenho)])
    add("P2", sprintf("%s — p calibrado pelos placebos %s (|t|)", x$espec, d), x$beta, NA, NA, cp[espec == x$espec & desenho == d, p_calibrado_t], "lp",
        sprintf("p por |β|: %.3f", cp[espec == x$espec & desenho == d, p_calibrado_beta])) }
tx <- R("P2_validacao_inferencia", "2_placebos_taxas_rejeicao.csv")
if (!is.null(tx)) for (k in which(tx$faixa_G == "todas")) { x <- tx[k]
  add("P2", sprintf("Placebo %s em %s: rejeição a 5%% (CR1)", x$desenho, x$espec), 100 * x$rej_cr1, NA, NA, NA, "%", sprintf("escores %.1f%%; %d réplicas", 100 * x$rej_escores, x$replicas)) }

# P3
r3 <- R("P3_validacao_dcdh_sdid", "2_reversivel_resumo.csv")
if (!is.null(r3)) for (k in which(r3$termo == "agregado")) add("P3", sprintf("dCDH reversível, tendência %.1f: viés do agregado", r3$tendencia[k]), r3$vies[k], NA, NA, NA, "unid. sim.", sprintf("cobertura IC95 %.1f%%", 100 * r3$cobertura_ic95[k]))
m3 <- R("P3_validacao_dcdh_sdid", "4_montecarlo_fatores.csv")
if (!is.null(m3)) for (k in seq_len(nrow(m3))) add("P3", sprintf("Monte Carlo fatores T0=%d: REQM SDID vs DiD", m3$T0[k]), m3$reqm_sdid[k], NA, NA, NA, "unid. sim.", sprintf("DiD %.2f; dif. máx. solver v1 × exato %.3f", m3$reqm_did[k], m3$max_dif_v1_exato[k]))

# P4
s4 <- R("P4_cesta_auditoria", "3_sensibilidade_associacao.csv")
if (!is.null(s4)) for (k in seq_len(nrow(s4))) add("P4", paste0("AF, ", s4$modelo[k]), s4$beta[k], s4$ic_inf[k], s4$ic_sup[k], s4$p[k], "lp", "associação entre unidades, não efeito causal")

# P5
r5 <- R("P5_endogeneidade_troca", "1_risco_de_troca.csv")
if (!is.null(r5)) for (k in which(r5$termo %in% c("e10", "dip10") & r5$modelo != "so_preco")) { x <- r5[k]
  add("P5", sprintf("Risco de %s ~ %s (%s)", x$risco, x$termo, x$modelo), x$beta, x$ic_inf, x$ic_sup, x$p, "p.p. por 10 lp", sprintf("taxa base %.2f%%", x$taxa_base_pct)) }
c5 <- J("P5_endogeneidade_troca", "2_coordenacao_calendario.json")
if (!is.null(c5)) {
  add("P5", "Outra UASG do mesmo CNPJ troca em ±2 meses (observado)", c5$pct_eventos_com_outra_uasg_do_cnpj_a_2_meses, NA, NA, c5$p_permutacao, "%",
      sprintf("esperado ao acaso %.1f%%; %d eventos em CNPJs com ≥2", c5$pct_esperado_meses_ao_acaso, c5$eventos_nesses_cnpjs))
  add("P5", "Concentração das trocas no calendário (χ²)", c5$qui_quadrado_calendario, NA, NA, c5$p_calendario, "χ²",
      paste0("meses com mais trocas: ", paste(head(c5$meses_com_mais_eventos$mes, 5), collapse = ", ")))
}
e5 <- R("P5_endogeneidade_troca", "3_efeito_comprador_associacao.csv")
if (!is.null(e5)) for (k in which(e5$termo %in% c("theta10", "AF"))) add("P5", paste0(e5$modelo[k], " [", e5$termo[k], "]"), e5$beta[k], e5$ic_inf[k], e5$ic_sup[k], e5$p[k], "", "")

# P6
u6 <- J("P6_duracao_aleatoria", "2_uniformidade_L.json")
if (!is.null(u6)) add("P6", "Uniformidade de L em [0,10] (KS D)", u6$ks_uniforme_D, NA, NA, u6$ks_p, "", sprintf("%.1f%% com L<0; identificação descartada", u6$pct_L_negativo))

# P7
t7 <- R("P7_heterogeneidade_formal", "heterogeneidade_testes_formais.csv")
if (!is.null(t7)) { u <- unique(t7[, .(tratamento, desfecho, grupo, wald_chi2, gl, p_wald_chi2)])
  for (k in seq_len(nrow(u))) add("P7", sprintf("Heterogeneidade de %s em %s por %s (Wald conjunto)", u$tratamento[k], u$desfecho[k], u$grupo[k]), u$wald_chi2[k], NA, NA, u$p_wald_chi2[k], "χ²", sprintf("%d gl", u$gl[k])) }

# P8
b8 <- R("P8_A1_bootstrap_referencia", "A1_C_bootstrap_M_fixo_vs_recalculado.csv")
if (!is.null(b8)) for (k in seq_len(nrow(b8))) add("P8", paste0("A1 Δ C, bootstrap com referência ", sub("M_", "", b8$bootstrap[k])), b8$delta[k], b8$ic_perc_inf[k], b8$ic_perc_sup[k], b8$p_centrado[k], "", sprintf("EP %.0f; B %d", b8$ep[k], b8$B[k]))

# P9
a9 <- R("P9_fornecedores_redes", "A_composicao_em_torno_das_trocas.csv")
if (!is.null(a9)) for (k in seq_len(nrow(a9))) add("P9", paste0("Composição: ", a9$desfecho[k]), a9$tau[k], a9$ic_perc_inf[k], a9$ic_perc_sup[k], a9$p_boot_conj[k], "", "mecanismo/composição, não efeito total")
for (f9 in c("B_pares_resumo.csv", "B_prevalencia_por_modo.csv", "B_associacao_preco_descritiva.csv", "C_incumbencia_associacao.csv")) {
  z <- R("P9_fornecedores_redes", f9); if (is.null(z)) next
  if ("beta" %in% names(z)) for (k in seq_len(nrow(z))) add("P9", paste0(z$modelo[k], " [", z$termo[k], "]"), z$beta[k], z$ic_inf[k], z$ic_sup[k], z$p[k], "", "descritivo")
  else for (k in seq_len(nrow(z))) add("P9", sub(".csv", "", f9), NA, NA, NA, NA, "", paste(names(z), unlist(lapply(z[k], function(v) if (is.numeric(v)) signif(v, 4) else v)), sep = "=", collapse = "; "))
}

q <- rbindlist(linhas, fill = TRUE)
num <- c("estimativa", "ic_inf", "ic_sup", "p")
q[, (num) := lapply(.SD, function(v) signif(as.numeric(v), 4)), .SDcols = num]
salvar_csv(q, E, "quadro_sintese_v2")
msg("linhas no quadro: ", nrow(q))
fechar_log()
