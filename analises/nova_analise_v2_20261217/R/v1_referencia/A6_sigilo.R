# =============================================================================
# A6_sigilo.R — orçamento sigiloso (S = 1) × aberto (S = 0) e o resultado do pregão
#
# H0: sem diferença condicional entre S = 1 e S = 0. Associações condicionais.
# Fonte: Compras.gov.br (na fonte pncp a flag de sigilo é zerada quando o
# sigilo cai, o que a tornaria função do desfecho). Produto × ano de publicação.
# Blocos: A descritivas; B brutas; C escada M1–M5 (D1–D5, V1, P1–P3);
# D CEM; E IPW/AIPW; F Oster; G IV leave-out; H estudo de eventos (UASGs que
# adotam ou abandonam o sigilo); I heterogeneidade (modo, esfera, quantidade,
# ano); K PDFs no AF (nº de fornecedores; ganho da etapa fechada).
# Família principal (Holm): D1, D2 e P3 em M3 e M4 (6 testes).
# Controles: ln q, modo, SRP, benefício; ln valor estimado da compra só nos
# desfechos que não dependem do estimado (D2–D4, P1–P3).
# Nota: notas_metodologicas/A6_sigilo.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_fatores.R")
abrir_log("A6_sigilo")
E <- "A6_sigilo"
it <- carregar_fator()
pr <- preparar_preco(it)
msg("itens de preço: ", nrow(pr), "; sigilosos: ", sum(pr$sigilo == 1))
CTRL <- c("lnq", "modo", "srp", "ben")

# A. descritivas
salvar_csv(pr[, .(itens = .N, compras = uniqueN(numero_controle_pncp), uasgs = uniqueN(uasg6), cnpjs = uniqueN(cnpj),
                  D1 = mean(D1, na.rm = TRUE), D2 = mean(D2, na.rm = TRUE), V1 = mean(V1, na.rm = TRUE),
                  com_R = mean(!is.na(R))), by = .(sigilo, ano_pub)][order(sigilo, ano_pub)], E, "A_descritivas")
top <- pr[sigilo == 1, .N, by = cnpj][order(-N)][, parcela := N / sum(N)][1:20]
salvar_csv(top, E, "A_concentracao_cnpj_sigilosos")
# B. brutas
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) brutas(pr, y, "sigilo"))), E, "B_testes_brutos")
# C. escada
dec <- it[decidido == TRUE]
dec[, `:=`(P1 = 100 * deserto, P2 = 100 * fracassado, P3 = 100 * homol)]
C <- rbindlist(list(
  escada(pr, "D1", "sigilo", CTRL, B = 9999L, com_vtot = FALSE),
  escada(pr, "D2", "sigilo", CTRL, B = 9999L),
  escada(pr, "D3", "sigilo", CTRL),
  escada(pr, "D4", "sigilo", CTRL),
  escada(pr, "D5", "sigilo", CTRL, com_vtot = FALSE),
  escada(pr, "V1", "sigilo", CTRL, com_vtot = FALSE),
  escada(dec, "P1", "sigilo", CTRL), escada(dec, "P2", "sigilo", CTRL),
  escada(dec, "P3", "sigilo", CTRL, B = 9999L)), fill = TRUE)
fam <- C[modelo %in% c("M3", "M4") & desfecho %in% c("D1", "D2", "P3")][, `:=`(p_holm = holm(p), p_holm_wcr = holm(p_wcr))]
C <- fam[, .(modelo, desfecho, p_holm, p_holm_wcr)][C, on = .(modelo, desfecho)]
salvar_csv(C, E, "C_escada")
rm(dec); gc(FALSE)
# D. CEM; E. IPW/AIPW; F. Oster
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) cem(pr, y, "sigilo"))), E, "D_cem")
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) ipw_aipw(pr, y, "sigilo"))), E, "E_ipw_aipw")
salvar_csv(rbindlist(lapply(c("D1", "D2", "V1"), function(y) oster(pr, y, "sigilo", CTRL))), E, "F_oster")
# G. IV leave-out: instrumento = parcela de itens sigilosos nas OUTRAS compras da UASG no mesmo ano
uy <- it[, .(s = sum(sigilo), n = .N), by = .(uasg6, ano_pub, numero_controle_pncp)]
uy[, `:=`(S_u = sum(s), N_u = sum(n)), by = .(uasg6, ano_pub)]
uy[, Z := fifelse(N_u - n > 0, (S_u - s) / (N_u - n), NA_real_)]
pz <- uy[, .(numero_controle_pncp, Z)][pr, on = "numero_controle_pncp"]
G <- rbindlist(lapply(c("D1", "D2", "V1"), function(y) {
  x <- pz[!is.na(Z) & !is.na(get(y)) & !is.na(ln_vtot)]
  m <- feols(as.formula(paste(y, "~ lnq + srp + ln_vtot | produto^ano_pub + uf^mes_pub + modo + ben | sigilo ~ Z")),
             x, cluster = ~cnpj, notes = FALSE, warn = FALSE)
  coef_tab(m, "fit_sigilo", "IV leave-out")[, `:=`(desfecho = y, F_primeiro_estagio = tryCatch(unlist(fitstat(m, "ivf1"))[[1]], error = function(e) NA_real_))]
}))
salvar_csv(G, E, "G_iv")
# H. estudo de eventos: UASG × trimestre; adoção = parcela sigilosa < 10% em 2 trimestres e > 50% nos 2 seguintes (persistente)
it[, tri := mes_pub %/% 3L]
ut <- it[, .(sh = mean(sigilo), n = .N), by = .(uasg6, tri)][n >= 5]
setorder(ut, uasg6, tri)
ut[, `:=`(l2 = shift(sh, 2), l1 = shift(sh, 1), f0 = sh, f1 = shift(sh, -1),
          t_l2 = shift(tri, 2), t_f1 = shift(tri, -1)), by = uasg6]
ad <- ut[!is.na(l2) & !is.na(f1) & t_f1 - t_l2 == 3 & ((l2 < .1 & l1 < .1 & f0 > .5 & f1 > .5) | (l2 > .5 & l1 > .5 & f0 < .1 & f1 < .1)),
         .(uasg6, tri0 = tri, sentido = fifelse(f0 > .5, 1L, -1L))][, .SD[1], by = uasg6]
nunca <- ut[, .(mx = max(sh), mn = min(sh)), by = uasg6][mx < .1 | mn > .5]
pr[, tri := mes_pub %/% 3L]
H <- rbindlist(lapply(c(1L, -1L), function(sg) {
  ev <- ad[sentido == sg]
  if (nrow(ev) < 5) return(data.table(sentido = sg, eventos = nrow(ev)))
  ctrl_u <- if (sg == 1L) nunca[mx < .1, uasg6] else nunca[mn > .5, uasg6]
  st <- rbindlist(lapply(seq_len(nrow(ev)), function(k) {
    w <- pr[tri >= ev$tri0[k] - 4 & tri <= ev$tri0[k] + 3 & uasg6 %in% c(ev$uasg6[k], ctrl_u) & !is.na(D2)]
    w[, `:=`(coorte = k, rel = tri - ev$tri0[k], tratada = as.integer(uasg6 == ev$uasg6[k]))]
  }))
  st[, rel_f := fifelse(tratada == 1L, rel, -99L)]
  m <- feols(D2 ~ i(rel_f, ref = c(-1L, -99L)) | coorte^uasg6^produto + coorte^tri, st, cluster = ~cnpj, notes = FALSE, warn = FALSE)
  ct <- coef_tab(m, NULL, paste("eventos sigilo sentido", sg))
  ct[, `:=`(sentido = sg, eventos = nrow(ev))]
}), fill = TRUE)
salvar_csv(H, E, "H_eventos")
# I. heterogeneidade (M3 por subgrupo)
pr[, terc_q := cut(frank(quantidade) / .N, c(0, 1/3, 2/3, 1), labels = FALSE, include.lowest = TRUE), by = produto]
# heterogeneidade: M3 estimado SEPARADAMENTE em cada subgrupo (a versão com interações
# esgotava a memória de 8 GB em 3 milhões de itens)
I <- rbindlist(lapply(c("modo", "esfera_c", "terc_q", "ano_pub"), function(h) rbindlist(lapply(c("D1", "D2"), function(y) {
  x <- pr[!is.na(get(y)) & !is.na(ln_vtot)]
  rbindlist(lapply(sort(unique(x[[h]])), function(lv) {
    xx <- x[get(h) == lv]
    if (nrow(xx) < 1000) return(NULL)
    m <- tryCatch(feols(as.formula(paste(y, "~ sigilo + lnq + srp + ln_vtot | produto^ano_pub + uf^mes_pub + uasg6 + modo + ben")),
                        xx, cluster = ~cnpj, notes = FALSE, warn = FALSE), error = function(e) NULL)
    if (is.null(m)) return(NULL)
    coef_tab(m, "sigilo", paste("M3 no subgrupo", h, "=", lv))[, `:=`(desfecho = y, grupo = h, nivel = as.character(lv))]
  }))
}))), fill = TRUE)
salvar_csv(I, E, "I_heterogeneidade")
# K. PDFs (Aberto-Fechado): nº de fornecedores e ganho da etapa fechada
pa <- ler_trab("parser_base", c("numero_controle_pncp", "numero_item", "modo_pdf", "status_extracao", "n_lic",
                                "valor_estimado", "melhor_lance_modo_aberto", "melhor_lance_modo_fechado"))
pa <- pa[modo_pdf == "Aberto/Fechado" & status_extracao == "OK" & !is.na(numero_controle_pncp)]
pa[, ganho := fifelse(valor_estimado > 0 & melhor_lance_modo_aberto > 0,
                      100 * (melhor_lance_modo_aberto - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf))) / valor_estimado,
                      NA_real_)]
# mesmo filtro de plausibilidade do D3: descontos da aberta e após a fechada em [−100, 99]
pa[, `:=`(d1_ = 100 * (1 - melhor_lance_modo_aberto / valor_estimado),
          dap_ = 100 * (1 - pmin(melhor_lance_modo_aberto, fcoalesce(as.numeric(melhor_lance_modo_fechado), Inf)) / valor_estimado))]
pa[!(d1_ >= -100 & d1_ <= 99 & dap_ >= -100 & dap_ <= 99), ganho := NA_real_]
pk <- pa[, .(numero_controle_pncp, numero_item, n_forn = n_lic, ganho)][it[modo == "AF"], on = .(numero_controle_pncp, numero_item), nomatch = 0]
pk[, ln_forn := log(n_forn)]
K <- rbind(escada(pk, "ln_forn", "sigilo", c("lnq", "srp", "ben"), rot = "ln nº de fornecedores (AF)")[modelo %in% c("M3", "M4")],
           escada(pk, "ganho", "sigilo", c("lnq", "srp", "ben"), rot = "ganho da etapa fechada (AF, p.p.)")[modelo %in% c("M3", "M4")], fill = TRUE)
salvar_csv(K, E, "K_pdf_af")
fechar_log()
