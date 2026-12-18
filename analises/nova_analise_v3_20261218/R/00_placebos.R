# =============================================================================
# 00_placebos.R — placebos nos dados reais dos painéis (código do P2 da V2, com
# sementes e B parametrizados para a reprodução e para as 1.000 réplicas da V3).
# D1 "propensão": parcelas AF permutadas entre CNPJs; cada compra vira AF* com a
#    probabilidade do CNPJ sorteado. Preserva: nº e tamanho das compras por CNPJ,
#    efeitos fixos, y real; NÃO preserva a ordem temporal do modo nem a ligação
#    modo × produto × tempo.
# D2 "adoção": cada CNPJ, com prob. 0,3, recebe mês fictício de adoção no seu
#    período ativo; AF* = 1 nas compras posteriores. Preserva correlação serial
#    dentro do órgão; não preserva a parcela AF real nem a sazonalidade das trocas.
# Hipótese de intercambialidade exigida para leitura como teste formal: o AF real
# seria uma realização desses mecanismos. Não há mecanismo de atribuição
# conhecido; por isso a leitura é DIAGNÓSTICA (tamanho sob mundos simulados).
# =============================================================================
placebo_painel <- function(sp, desenho, R, semente, semente_wcr = function(r) semente + r, B_wcr = 399L,
                           de = 1L, sh_estado = NULL) {
  d <- copy(sp$d)
  m0 <- feols(as.formula(sp$f), d, cluster = ~cnpj, fixef.rm = "singletons", notes = FALSE, warn = FALSE)
  d <- d[obs(m0)]
  compras <- unique(d[, .(numero_controle_pncp, cnpj, mes_abe, AF)])
  sh <- compras[, .(p = mean(AF), n = .N, m_min = min(mes_abe), m_max = max(mes_abe)), by = cnpj]
  set.seed(semente)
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
    if (r < de) next                      # avança o gerador até o lote pedido (retomada)
    d[cpf, on = "numero_controle_pncp", AFp := i.AFp]
    if (uniqueN(d$AFp) < 2) next
    rr <- residualizar(d, sp$y, "AFp", sp$fe, setdiff(sp$ctrl, "FA"), NULL, "cnpj")
    if (sum(rr$x^2) < 1e-8) next
    w <- wcr(rr, B = B_wcr, ic = FALSE, semente = semente_wcr(r))
    out[[r]] <- data.table(r = r, beta = w$beta, ep = w$ep_cr1, G = w$G, p_cr1 = 2 * pt(-abs(w$beta / w$ep_cr1), w$G - 1),
                           p_escores = w$p_wcr, g_efetivo = w$g_efetivo)
    if (r %% 25 == 0) msg(sp$y, " ", desenho, ": ", r, " de ", R)
  }
  rbindlist(out)[, desenho := desenho]
}
