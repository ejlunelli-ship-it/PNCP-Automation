# =============================================================================
# P2_validacao_inferencia.R — validação computacional da inferência nos painéis
# associativos (parecer, item 5), nos DADOS REAIS.
#
# Especificações: A2 principal (100·ln P ~ AF + FA + ln q + SRP + benefício + UF
# | CNPJ×produto + produto×mês; prioritárias) e A5 E3 (índice e ~ AF + ln q |
# UASG + produto×trimestre; cesta). Cluster CNPJ.
#
#  1. WCR CLÁSSICO com reestimação completa (restrito sob β = 0, pesos de Webb,
#     B = 399): y* = ŷ_r + v_g·û_r e o modelo inteiro (todos os efeitos fixos) é
#     reestimado em cada réplica; estatística t com CR1. Comparado com o CR1 e com
#     o bootstrap de escores da 1ª versão (B = 9.999).
#  2. PLACEBOS nos dados reais (efeito verdadeiro = 0), com dois desenhos:
#     D1 "propensão": cada CNPJ recebe a parcela AF de outro CNPJ sorteado
#        (permutação das parcelas entre CNPJs); cada compra do CNPJ vira AF* com
#        essa probabilidade. Mantém a desigualdade de tamanhos e a concentração.
#     D2 "adoção": cada CNPJ, com probabilidade 0,3, recebe um mês fictício de
#        adoção sorteado no seu período ativo; AF* = 1 nas compras posteriores.
#        Reproduz correlação serial dentro do órgão.
#     Em cada réplica: CR1 e bootstrap de escores (B = 399), G* da réplica.
#     Taxa de rejeição a 5%, total e por faixa de G*.
# O G* deixa de ser critério único de robustez: é reportado ao lado destas taxas.
# Nota: notas_metodologicas/P2_validacao_inferencia.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_amostras.R"); source("R/00_fatores.R")
abrir_log("P2_validacao_inferencia")
E <- "P2_validacao_inferencia"
R_PLAC <- as.integer(Sys.getenv("P2_R", "300"))
B_WCR <- as.integer(Sys.getenv("P2_B_WCR", "399"))

pr <- ler_trab("preco")
dA2 <- amostra_painel("prioritarias", pr = pr)
dA2[, ben := factor(beneficio)]
ck <- ler_rds("cesta")
dA5 <- pr[modo %in% c("A", "AF")]
dA5 <- ck$cesta[dA5, on = c(familia = "produto"), nomatch = 0][!is.na(e)]
dA5[, `:=`(produto = familia, AF = as.integer(modo == "AF"))]
rm(pr); gc(FALSE)
specs <- list(
  A2 = list(d = dA2, y = "lnP100", x = "AF", ctrl = c("FA", "lnq", "srp"), fe = c("cnpj^produto", "produto^mes_abe", "ben", "uf"),
            f = "lnP100 ~ AF + FA + lnq + srp + ben + uf | cnpj^produto + produto^mes_abe",
            fr = "Y ~ FA + lnq + srp + ben + uf | cnpj^produto + produto^mes_abe"),
  A5 = list(d = dA5, y = "e", x = "AF", ctrl = "lnq", fe = c("uasg6", "produto^trim_abe"),
            f = "e ~ AF + lnq | uasg6 + produto^trim_abe", fr = "Y ~ lnq | uasg6 + produto^trim_abe"))
rm(dA2, dA5); gc(FALSE)

# ---------------------------------------------------------------------------
# 1. WCR clássico com reestimação
# ---------------------------------------------------------------------------
wcr_classico <- function(sp, B = B_WCR, bloco = 40L) {
  m <- feols(as.formula(sp$f), sp$d, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  d <- sp$d[obs(m)]
  t_obs <- coef(m)["AF"] / se(m)["AF"]
  d[, Y := get(sp$y)]
  mr <- feols(as.formula(sp$fr), d, notes = FALSE, warn = FALSE)
  yh <- fitted(mr); ur <- resid(mr)
  stopifnot(length(yh) == nrow(d))
  g <- as.integer(factor(d$cnpj)); G <- max(g)
  set.seed(SEMENTE)
  V <- pesos_webb(B, G)
  ts <- numeric(0)
  rhs <- sub("^[^~]+~", "", sp$f)
  for (ini in seq(1L, B, by = bloco)) {
    idx <- ini:min(B, ini + bloco - 1L)
    Ys <- sapply(idx, function(bb) yh + V[bb, g] * ur)
    colnames(Ys) <- paste0("ys", idx)
    dd <- cbind(d[, c("AF", all.vars(as.formula(paste("~", gsub("\\|", "+", rhs)))), "cnpj"), with = FALSE], Ys)
    dd <- dd[, unique(names(dd)), with = FALSE]
    fm <- as.formula(paste0("c(", paste(colnames(Ys), collapse = ","), ") ~", rhs))
    mm <- feols(fm, dd, cluster = ~cnpj, fixef.rm = "none", notes = FALSE, warn = FALSE)
    ts <- c(ts, vapply(seq_along(idx), function(j) { z <- mm[[j]]; coef(z)["AF"] / se(z)["AF"] }, 0))
    rm(Ys, dd, mm); gc(FALSE)
  }
  rr <- residualizar(d, sp$y, sp$x, sp$fe, sp$ctrl, NULL, "cnpj")
  ws <- wcr(rr, B = 9999L, ic = FALSE)
  data.table(beta = coef(m)["AF"], ep_cr1 = se(m)["AF"], p_cr1 = pvalue(m)["AF"],
             p_wcr_classico = (sum(abs(ts) >= abs(t_obs)) + 1) / (length(ts) + 1), B_classico = length(ts),
             p_escores_v1 = ws$p_wcr, g_efetivo = ws$g_efetivo, G = ws$G, N = nrow(d))
}
tab1 <- rbindlist(lapply(names(specs), function(nm) cbind(espec = nm, wcr_classico(specs[[nm]]))))
salvar_csv(tab1, E, "1_wcr_classico_vs_escores")

# ---------------------------------------------------------------------------
# 2. Placebos nos dados reais
# ---------------------------------------------------------------------------
placebo <- function(sp, desenho, R = R_PLAC) {
  d <- copy(sp$d)
  m0 <- feols(as.formula(sp$f), d, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  d <- d[obs(m0)]
  compras <- unique(d[, .(numero_controle_pncp, cnpj, mes_abe, AF)])
  sh <- compras[, .(p = mean(AF), n = .N, m_min = min(mes_abe), m_max = max(mes_abe)), by = cnpj]
  set.seed(SEMENTE + if (desenho == "D1") 11L else 22L)
  out <- vector("list", R)
  for (r in seq_len(R)) {
    if (desenho == "D1") {
      sh[, pf := sample(p)]
      cpf <- sh[compras, on = "cnpj"][, AFp := as.integer(runif(.N) < pf)]
    } else {
      sh[, adota := runif(.N) < 0.3]
      sh[, m_ad := fifelse(adota & m_max > m_min, m_min + 1L + floor(runif(.N) * (m_max - m_min)), NA_real_)]
      cpf <- sh[compras, on = "cnpj"][, AFp := as.integer(!is.na(m_ad) & mes_abe >= m_ad)]
    }
    d[cpf, on = "numero_controle_pncp", AFp := i.AFp]
    if (uniqueN(d$AFp) < 2) next
    rr <- residualizar(d, sp$y, "AFp", sp$fe, setdiff(sp$ctrl, "FA"), NULL, "cnpj")
    if (sum(rr$x^2) < 1e-8) next
    w <- wcr(rr, B = 399L, ic = FALSE, semente = SEMENTE + r)
    out[[r]] <- data.table(r = r, beta = w$beta, ep = w$ep_cr1, G = w$G, p_cr1 = 2 * pt(-abs(w$beta / w$ep_cr1), w$G - 1),
                           p_escores = w$p_wcr, g_efetivo = w$g_efetivo)
    if (r %% 25 == 0) msg(sp$y, " ", desenho, ": ", r, " de ", R)
  }
  rbindlist(out)[, desenho := desenho]
}
sims <- rbindlist(lapply(names(specs), function(nm) rbindlist(lapply(c("D1", "D2"), function(ds)
  placebo(specs[[nm]], ds)[, espec := nm]))))
salvar_csv(sims, E, "2_placebos_replicas")
sims[, faixa_G := cut(g_efetivo, c(0, 5, 10, 20, 40, Inf), right = FALSE,
                      labels = c("G*<5", "5≤G*<10", "10≤G*<20", "20≤G*<40", "G*≥40"))]
resumo <- rbind(
  sims[, .(faixa_G = "todas", replicas = .N, g_mediano = median(g_efetivo), rej_cr1 = mean(p_cr1 < .05), rej_escores = mean(p_escores < .05)), by = .(espec, desenho)],
  sims[, .(replicas = .N, g_mediano = median(g_efetivo), rej_cr1 = mean(p_cr1 < .05), rej_escores = mean(p_escores < .05)), by = .(espec, desenho, faixa_G)][, faixa_G := as.character(faixa_G)],
  fill = TRUE)
resumo[, ep_mc_5pct := sqrt(.05 * .95 / replicas)]
setorder(resumo, espec, desenho, faixa_G)
salvar_csv(resumo, E, "2_placebos_taxas_rejeicao")
fechar_log()
