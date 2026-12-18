# =============================================================================
# 03_amostra_fixa.R — M2: conciliação dos universos (C1 × P5 × P4) e grade
# amostra × definição do produto × efeitos fixos na MESMA amostra; seleção das
# descrições PDF por fatores pré-tratamento.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
abrir_log("03_amostra_fixa")
E <- "03_amostra_fixa"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0
un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out

# ---------------------------------------------------------------------------
# 1. Conciliação dos eventos: 335 detectados → C1 (158) e P5 (99 adoções, 66 abandonos)
# ---------------------------------------------------------------------------
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e"); OeR <- O("eR"); Omix <- O("mix")
jm <- function(Ob, a, z) soma_jan(Ob$CS, a, z) / soma_jan(Ob$CC, a, z)
ev <- copy(b$ev_abe)
ev[, `:=`(mes = mes_txt(ti + b$M0 - 1L))]
ev[, janela_C1 := ti - 6 >= 1 & ti + 5 <= T_out]
ev[, c_pre := mapply(function(u, t) if (t - 6 >= 1) soma_jan(Oe$CC, t - 6, t - 1)[u] else NA_real_, ui, ti)]
ev[, c_pos := mapply(function(u, t) if (t + 5 <= T) soma_jan(Oe$CC, t, t + 5)[u] else NA_real_, ui, ti)]
ev[, tratada_cmin2 := !is.na(c_pre) & !is.na(c_pos) & c_pre >= 2 & c_pos >= 2]
ev[, no_C1 := paste(ui, ti) %in% x0$r[, paste(ui, ti)]]
# P5: mesma população da regressão de risco (mês 7..T_out; ≥ 5 compras; estável; regressores existentes)
ev[, p5_mes := ti >= 7 & ti <= T_out]
ev[, n_pre := mapply(function(u, t) if (t >= 7) soma_jan(b$modo_abe$CA, t - 6, t - 1)[u] + soma_jan(b$modo_abe$CAF, t - 6, t - 1)[u] else NA_real_, ui, ti)]
ev[, sh_pre := mapply(function(u, t) if (t >= 7) soma_jan(b$modo_abe$CAF, t - 6, t - 1)[u] else NA_real_, ui, ti) / n_pre]
ev[, p5_estavel := !is.na(n_pre) & n_pre >= 5 & ((s == 1L & sh_pre <= .10) | (s == -1L & sh_pre >= .90))]
ev[, p5_regressores := mapply(function(u, t) if (t < 7) FALSE else all(is.finite(c(jm(Oe, t - 6, t - 1)[u], jm(OeR, t - 6, t - 1)[u], jm(Omix, t - 6, t - 1)[u],
                                                                                 jm(Oe, t - 3, t - 1)[u] - jm(Oe, t - 6, t - 4)[u]))), ui, ti)]
ev[, no_P5 := p5_mes & p5_estavel & p5_regressores]
ev[, motivo_fora_C1 := fcase(no_C1, "no C1", !janela_C1, "janela [m−6, m+5] fora de 2022-11..2026-03",
                             !tratada_cmin2, "tratada com < 2 compras com índice em alguma meia janela",
                             default = "< 5 controles limpos")]
ev[, motivo_fora_P5 := fcase(no_P5, "no P5", !p5_mes, "mês fora de 2023-05..2026-03", !p5_estavel, "não estável no pré (≥ 5 compras e parcela ≤ 10% / ≥ 90%)",
                             default = "regressor de preço ausente no pré")]
salvar_csv(ev[, .(uasg6, cnpj, mes, s, estrito, janela_C1, tratada_cmin2, no_C1, motivo_fora_C1, p5_estavel, p5_regressores, no_P5, motivo_fora_P5)],
           E, "1_eventos_inclusao_C1_P5")
salvar_csv(ev[, .N, by = .(sentido = fifelse(s == 1L, "A→AF", "AF→A"), motivo_fora_C1, motivo_fora_P5)][order(sentido, -N)], E, "1_conciliacao_C1_P5")
salvar_csv(ev[, .(detectados = .N, no_C1 = sum(no_C1), no_P5 = sum(no_P5), nos_dois = sum(no_C1 & no_P5)), by = .(sentido = fifelse(s == 1L, "A→AF", "AF→A"))],
           E, "1_contagens")

# ---------------------------------------------------------------------------
# 2. Grade na mesma amostra (associação entre unidades; não é o estimando do C1)
# ---------------------------------------------------------------------------
d <- ler_trab("p4_itens")
d[, tem_desc := !is.na(assinatura)]
dd <- d[tem_desc == TRUE]
fit <- function(f, dt, rm = "singletons") feols(as.formula(f), dt, cluster = ~cnpj, fixef.rm = rm, notes = FALSE, warn = FALSE)
# amostra FIXA: observações do modelo mais exigente (UASG × família × assinatura + família × assinatura × trimestre)
m_max <- fit("y ~ AF + lnq | uasg6^prod_sig + prod_sig^trim_abe", dd)
S_fixa <- dd[obs(m_max)]
m_min <- fit("y ~ AF + lnq | uasg6 + familia^trim_abe", dd)
S_desc <- dd[obs(m_min)]
m_all <- fit("y ~ AF + lnq | uasg6 + familia^trim_abe", d)
S_cesta <- d[obs(m_all)]
msg(sprintf("amostras: cesta %d; com descrição %d; fixa %d", nrow(S_cesta), nrow(S_desc), nrow(S_fixa)))
linha <- function(f, dt, amostra, prod, fe, y = "y") {
  m <- fit(f, dt, rm = "none")
  o <- dt[obs(m)]
  fes <- strsplit(sub(".*\\|", "", f), "\\+")[[1]] |> trimws()
  rr <- residualizar(o, y, "AF", fes, "lnq", NULL, "cnpj")
  g <- g_efetivo(rr)
  ct <- coef_tab(m, "AF", f)
  cel <- if (prod == "família") paste(o$familia, o$trim_abe) else paste(o$prod_sig, o$trim_abe)
  sup <- data.table(cel = cel, AF = o$AF)[, .(ambos = uniqueN(AF) == 2), by = cel]
  data.table(amostra = amostra, produto = prod, efeitos_fixos = fe, desfecho = y, beta_lp = ct$beta, ep_cr1 = ct$ep, ic_inf = ct$ic_inf, ic_sup = ct$ic_sup,
             p = ct$p, N_itens = nrow(o), N_compras = uniqueN(o$numero_controle_pncp), N_UASGs = uniqueN(o$uasg6), N_CNPJs = uniqueN(o$cnpj),
             G_efetivo = g, pct_AF = 100 * mean(o$AF), celulas = nrow(sup), pct_celulas_com_os_dois_modos = 100 * mean(sup$ambos))
}
grade <- list()
for (am in list(list("cesta inteira (sem exigir descrição)", S_cesta), list("itens com descrição PDF", S_desc), list("FIXA: identificável no modelo mais exigente", S_fixa))) {
  nm <- am[[1]]; dt <- am[[2]]
  grade[[length(grade) + 1]] <- linha("y ~ AF + lnq | uasg6 + familia^trim_abe", dt, nm, "família", "UASG + produto×trimestre")
  grade[[length(grade) + 1]] <- linha("y ~ AF + lnq | uasg6^familia + familia^trim_abe", dt, nm, "família", "UASG×produto + produto×trimestre")
  grade[[length(grade) + 1]] <- linha("e ~ AF + lnq | uasg6 + familia^trim_abe", dt[!is.na(e)], nm, "família", "UASG + produto×trimestre (A5, desfecho e)", y = "e")
  if (nm != "cesta inteira (sem exigir descrição)") {
    grade[[length(grade) + 1]] <- linha("y ~ AF + lnq | uasg6 + prod_sig^trim_abe", dt, nm, "família×assinatura", "UASG + produto×trimestre")
    grade[[length(grade) + 1]] <- linha("y ~ AF + lnq | uasg6^prod_sig + prod_sig^trim_abe", dt, nm, "família×assinatura", "UASG×produto + produto×trimestre")
    grade[[length(grade) + 1]] <- linha("y ~ AF + lnq | uasg6 + familia^trim_abe", dt[homog_base == TRUE], paste(nm, "∩ famílias homogêneas (base)"), "família", "UASG + produto×trimestre")
  }
}
grade <- rbindlist(grade)
salvar_csv(grade, E, "2_grade_amostra_produto_efeitos_fixos")
# decomposição: na amostra fixa, quanto muda por especificação; entre amostras, mesma especificação
salvar_json(list(
  nota = "Mudanças DENTRO de uma amostra são de especificação; mudanças da mesma especificação ENTRE amostras são de população. Ambas são associações entre unidades.",
  fixa_familia_UASG = grade[startsWith(amostra, "FIXA") & produto == "família" & efeitos_fixos == "UASG + produto×trimestre" & desfecho == "y", beta_lp],
  fixa_assinatura_UASGxproduto = grade[startsWith(amostra, "FIXA") & produto == "família×assinatura" & efeitos_fixos == "UASG×produto + produto×trimestre", beta_lp],
  cesta_familia_UASG = grade[startsWith(amostra, "cesta") & efeitos_fixos == "UASG + produto×trimestre" & desfecho == "y", beta_lp]), E, "2_decomposicao")

# ---------------------------------------------------------------------------
# 3. Seleção das descrições PDF: fatores pré-tratamento
# ---------------------------------------------------------------------------
d[, `:=`(tem_desc100 = 100 * tem_desc, medic = as.integer(classe %/% 100L == 65L), ano = factor(ano_abe))]
sel <- rbind(
  coef_tab(feols(tem_desc100 ~ AF | trim_abe, d, cluster = ~cnpj, notes = FALSE, warn = FALSE), "AF", "descrição ~ AF | trimestre (bruto)"),
  coef_tab(feols(tem_desc100 ~ AF + lnq + sigilo + srp + medic | trim_abe + esfera_c + uf, d, cluster = ~cnpj, notes = FALSE, warn = FALSE),
           c("AF", "lnq", "sigilo", "srp", "medic"), "descrição ~ AF + pré-tratamento | trimestre + esfera + UF"),
  coef_tab(feols(tem_desc100 ~ AF + lnq + sigilo + srp | uasg6 + familia^trim_abe, d, cluster = ~cnpj, notes = FALSE, warn = FALSE),
           c("AF", "lnq", "sigilo", "srp"), "descrição ~ AF + pré-tratamento | UASG + produto×trimestre"), fill = TRUE)
salvar_csv(sel, E, "3_selecao_descricao_regressoes")
salvar_csv(d[, .(itens = .N, pct_com_descricao = 100 * mean(tem_desc), lnq_medio = mean(lnq, na.rm = TRUE), pct_sigilo = 100 * mean(sigilo, na.rm = TRUE),
                 pct_srp = 100 * mean(srp, na.rm = TRUE), pct_medicamento = 100 * mean(medic, na.rm = TRUE), y_medio = mean(y)),
             by = .(modo, tem_desc)][order(modo, tem_desc)], E, "3_contraste_com_sem_descricao")
# a associação difere entre itens com e sem descrição? (mesma especificação A5-P4)
salvar_csv(rbind(
  coef_tab(fit("y ~ AF + lnq | uasg6 + familia^trim_abe", d[tem_desc == TRUE]), "AF", "com descrição"),
  coef_tab(fit("y ~ AF + lnq | uasg6 + familia^trim_abe", d[tem_desc == FALSE]), "AF", "sem descrição"),
  coef_tab(fit("y ~ AF + AF:tem_desc + tem_desc + lnq | uasg6 + familia^trim_abe", d), c("AF", "AF:tem_descTRUE"), "interação AF × descrição")), E, "3_associacao_com_sem_descricao")
fechar_log()
