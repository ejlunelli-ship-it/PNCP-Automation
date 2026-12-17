# =============================================================================
# A5_cesta_associacao.R — associação A × AF no índice de preço da cesta
#
# Amostra: itens da base de preço (Menor preço, homologado, P > 0) dos modos A e
# AF cujo produto está na cesta congelada (D4). Níveis: cesta inteira (A + B),
# só A, e A ∩ rigoroso (o análogo da S1).
# Desfecho: Y = 100·[ln P − ln R_{c,t,−u}], referência do produto no trimestre
# nas OUTRAS UASGs (≥ 5 itens de ≥ 3 UASGs). A1 geométrica (principal, = índice
# e), A2 aritmética, A3 mediana. |Y_A1| ≤ 100·ln 10.
# Escada E (efeito do modo na cesta): E1 bruto; E2 UASG + produto×trimestre;
# E3 (principal) E2 + ln q; E4 + SRP; E5 + sigilo; E6 + SRP + sigilo;
# E7 UASG×produto + produto×trimestre + ln q; E8 UASG + produto×mês + ln q;
# E9 UASG + órgão×ano + produto×trimestre + ln q; E10 E3 por tercil de q no produto.
# Escada M (efeitos fixos, sem exigir a referência): 100·ln P com
# M1 UF×produto×trimestre + CNPJ; M2 M1 + CNPJ×produto; M3 CNPJ×produto×trimestre;
# M4 UF×produto×trimestre + UASG×produto; M5 UASG×produto×trimestre.
# Inferência: CR1 por CNPJ; duas vias (CNPJ, produto); bootstrap de escores em
# E3 e M1–M5; G*; regra G* ≥ 20 para "robusto". Exclusão exata dos 10 órgãos
# de maior contribuição em E3.
# Nota: notas_metodologicas/A5_cesta_associacao.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_fatores.R")
abrir_log("A5_cesta_associacao")
E <- "A5_cesta_associacao"

ck <- readRDS(file.path(DIR_TRAB, "cesta.rds"))
pr <- ler_trab("preco")
pr <- pr[modo %in% c("A", "AF")]
pr <- ck$cesta[pr, on = c(familia = "produto"), nomatch = 0]
pr[, produto := familia]
pr[, AF := as.integer(modo == "AF")]
pr[, lnP100 := 100 * lnP]
pr[, terc_q := cut(frank(quantidade, ties.method = "average") / .N, c(0, 1/3, 2/3, 1), labels = FALSE, include.lowest = TRUE), by = produto]
msg("itens da cesta com preço (A/AF): ", nrow(pr))

# referências alternativas A2 (aritmética) e A3 (mediana) leave-one-UASG-out
refs_alt <- function(d) {
  d <- copy(d)
  d[, cel := paste(produto, trim_abe)]
  nu <- unique(d[, .(cel, uasg6)])[, .(U = .N), by = cel]
  a2 <- nu[d[, .(S = sum(P), N = .N), by = cel], on = "cel"][d[, .(Su = sum(P), Nu = .N), by = .(cel, uasg6)], on = "cel"]
  a2[, A2 := fifelse(N - Nu >= 5 & U - 1 >= 3, (S - Su) / (N - Nu), NA_real_)]
  # mediana leave-one-UASG-out exata (mediana_sem; ≥ 5 itens de ≥ 3 outras UASGs)
  a3 <- d[, { m <- mediana_sem(P, uasg6, min_itens = 5L, min_cnpj = 3L); .(uasg6 = names(m), A3 = unname(m)) }, by = cel]
  d <- a2[, .(cel, uasg6, A2)][d, on = .(cel, uasg6)]
  d <- a3[d, on = .(cel, uasg6)]
  d[, `:=`(Y_A2 = 100 * (lnP - log(A2)), Y_A3 = 100 * (lnP - log(A3)))]
  d
}
niveis <- list(cesta = pr, A = pr[classe_hom == "A"], A_rigoroso = pr[nivel == "A_rigoroso"])

est <- function(f, d, rot, cl = ~cnpj, boot = FALSE, fe_res = NULL, ctrl = character()) {
  m <- tryCatch(feols(as.formula(f), d, cluster = cl, fixef.rm = "singletons", notes = FALSE, warn = FALSE), error = function(e) NULL)
  if (is.null(m)) return(data.table(modelo = rot))
  r <- coef_tab(m, "AF", rot)
  y <- all.vars(as.formula(f))[1]
  if (boot && !is.null(fe_res)) {
    rr <- residualizar(d[obs(m)], y, "AF", fe_res, ctrl, NULL, "cnpj")
    w <- wcr(rr, B = 9999L)
    r[, `:=`(p_wcr = w$p_wcr, ic_wcr_inf = w$ic_wcr_inf, ic_wcr_sup = w$ic_wcr_sup, g_efetivo = w$g_efetivo, G = w$G)]
    attr(r, "rr") <- rr
  }
  r
}
todos <- list()
for (nv in names(niveis)) {
  d <- niveis[[nv]][!is.na(e)]
  if (nrow(d) < 1000) next
  msg("nível ", nv, ": ", nrow(d), " itens com Y_A1")
  R <- list()
  R$E1 <- est("e ~ AF", d, "E1 bruto")
  e3 <- est("e ~ AF + lnq | uasg6 + produto^trim_abe", d, "E3 (principal)", boot = TRUE,
            fe_res = c("uasg6", "produto^trim_abe"), ctrl = "lnq")
  R$E2 <- est("e ~ AF | uasg6 + produto^trim_abe", d, "E2 UASG + produto×trimestre")
  R$E3 <- e3
  R$E3_2v <- est("e ~ AF + lnq | uasg6 + produto^trim_abe", d, "E3 duas vias CNPJ+produto", cl = ~cnpj + produto)
  R$E4 <- est("e ~ AF + lnq + srp | uasg6 + produto^trim_abe", d, "E4 + SRP")
  R$E5 <- est("e ~ AF + lnq + sigilo | uasg6 + produto^trim_abe", d, "E5 + sigilo")
  R$E6 <- est("e ~ AF + lnq + srp + sigilo | uasg6 + produto^trim_abe", d, "E6 + SRP + sigilo")
  R$E7 <- est("e ~ AF + lnq | uasg6^produto + produto^trim_abe", d, "E7 UASG×produto + produto×trimestre")
  R$E8 <- est("e ~ AF + lnq | uasg6 + produto^mes_abe", d, "E8 UASG + produto×mês")
  R$E9 <- est("e ~ AF + lnq | uasg6 + cnpj^ano_abe + produto^trim_abe", d, "E9 + órgão×ano")
  for (tq in 1:3) R[[paste0("E10_", tq)]] <- est("e ~ AF + lnq | uasg6 + produto^trim_abe", d[terc_q == tq], paste0("E10 tercil de quantidade ", tq))
  if (nv == "cesta") {
    # exclusão exata dos 10 órgãos de maior contribuição na variação do AF em E3
    rr <- attr(e3, "rr")
    contrib <- data.table(cnpj = rr$cl, x2 = rr$x^2)[, .(s = sum(x2)), by = cnpj][order(-s)][, s := s / sum(s)]
    salvar_csv(contrib[1:30], E, "contribuicao_orgaos_E3_cesta")
    for (j in 1:10) R[[paste0("sem_top", j)]] <- est("e ~ AF + lnq | uasg6 + produto^trim_abe", d[!cnpj %in% contrib$cnpj[1:j]],
                                                      paste0("E3 sem os ", j, " órgãos de maior contribuição"))
    # referências alternativas (mesma amostra e amostra própria)
    da <- refs_alt(niveis[[nv]])
    for (yy in c("Y_A2", "Y_A3")) {
      dd <- da[!is.na(get(yy)) & abs(get(yy)) <= 100 * log(10)]
      R[[yy]] <- est(paste(yy, "~ AF + lnq | uasg6 + produto^trim_abe"), dd, paste("E3 referência", yy, "(amostra própria)"))
      dc <- da[!is.na(e) & !is.na(get(yy)) & abs(get(yy)) <= 100 * log(10)]
      R[[paste0(yy, "_c")]] <- est(paste(yy, "~ AF + lnq | uasg6 + produto^trim_abe"), dc, paste("E3 referência", yy, "(amostra comum)"))
      R[[paste0("A1_c_", yy)]] <- est("e ~ AF + lnq | uasg6 + produto^trim_abe", dc, paste("E3 referência A1 (amostra comum com", yy, ")"))
    }
    rm(da); gc(FALSE)
  }
  # escada M (100·ln P, sem exigir referência)
  dm <- niveis[[nv]]
  fm <- list(M1 = c("uf^produto^trim_abe", "cnpj"), M2 = c("uf^produto^trim_abe", "cnpj", "cnpj^produto"),
             M3 = c("cnpj^produto^trim_abe"), M4 = c("uf^produto^trim_abe", "uasg6^produto"), M5 = c("uasg6^produto^trim_abe"))
  for (mn in names(fm)) R[[mn]] <- est(paste("lnP100 ~ AF + lnq |", paste(fm[[mn]], collapse = " + ")), dm, paste(mn),
                                       boot = TRUE, fe_res = fm[[mn]], ctrl = "lnq")
  tab <- rbindlist(lapply(R, function(z) { attr(z, "rr") <- NULL; z }), fill = TRUE)
  tab[, `:=`(nivel = nv, pct = pct(beta), robusto_G20 = !is.na(g_efetivo) & g_efetivo >= 20)]
  todos[[nv]] <- tab
}
res <- rbindlist(todos, fill = TRUE)
salvar_csv(res, E, "coeficientes")
salvar_csv(rbindlist(lapply(names(niveis), function(nv) niveis[[nv]][, .(nivel = nv, itens = .N, com_Y = sum(!is.na(e)),
  compras = uniqueN(numero_controle_pncp), uasgs = uniqueN(uasg6), cnpjs = uniqueN(cnpj), produtos = uniqueN(produto),
  Y_media = mean(e, na.rm = TRUE), Y_mediana = median(e, na.rm = TRUE)), by = modo])), E, "descritivas")
fechar_log()
