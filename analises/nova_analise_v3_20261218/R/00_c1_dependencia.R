# =============================================================================
# 00_c1_dependencia.R — funções da 2ª versão para o estudo de eventos (C1)
# que levam em conta a REUTILIZAÇÃO DE CONTROLES entre eventos.
#
# O estimador é τ = Σ_k ω_k s_k (Δ_t(k) − m̄_k), ω_k = w_k / Σ w, m̄_k = média de
# Δ nos controles limpos C_k. Uma mesma UASG (e um mesmo CNPJ) pode ser controle
# de vários eventos e tratada em outro. A inferência da 1ª versão (CR1 por CNPJ
# da tratada) trata m̄_k como fixo. Aqui há três alternativas:
#
#  1. variancia_if(): variância pela função de influência, com clusters = CNPJ de
#     TODAS as unidades envolvidas (tratadas e controles). τ − τ0 é linear nos
#     desvios ε: tratada ε̂ = Δ_t − m̄_k − s_k τ̂ (peso a = ω_k s_k); controle
#     ε̂ = Δ_c − m̄_k (peso a = −ω_k s_k / n_k). ψ_g = Σ_{(u,k) ∈ g} a ε̂;
#     V = G/(G−1) Σ_g ψ_g².
#  2. boot_conjunto(): bootstrap de pares que sorteia CNPJs (com reposição) do
#     conjunto UNIÃO de tratadas e controles e RECALCULA cada contraste: a média
#     dos controles passa a ser ponderada pelas multiplicidades dos seus CNPJs, e
#     o evento entra com a multiplicidade do CNPJ da tratada. Evento com menos de
#     5 controles distintos sorteados sai da réplica (mesma regra da estimação).
#     Os pesos de precisão (a, b) ficam fixos (estimados nos placebos).
#  3. cluster por UASG da tratada (perspectiva de desenho de Abadie et al. 2023:
#     o modo é escolhido pela unidade; o CNPJ é o agrupamento conservador).
#
# contrastes() devolve, por evento, Δ da tratada e o vetor de Δ dos controles,
# para que as três funções acima e o bootstrap conjunto de vários contrastes
# (perfil, F1 com τ) usem exatamente os mesmos controles da estimação.
# =============================================================================

contrastes <- function(evs, O, base, W = 6L, cmin = 2L, rel_a = c(-W, -1L), rel_b = c(0L, W - 1L),
                       O_am = O, ab, pool = NULL, mesma_esfera = TRUE, rotulo = "") {
  r <- did_eventos(evs, O, base$modo_abe, base$un, base$prox_abe, W = W, cmin = cmin, rel_a = rel_a, rel_b = rel_b,
                   O_am = O_am, guardar_controles = TRUE, pool = pool, mesma_esfera = mesma_esfera)
  if (!nrow(r)) return(NULL)
  ctl <- attr(r, "controles")
  lst <- lapply(seq_len(nrow(r)), function(i) {
    t <- r$ti[i]; cc <- ctl[[r$k[i]]]
    Ya <- soma_jan(O$CS, t + rel_a[1], t + rel_a[2])[cc] / soma_jan(O$CC, t + rel_a[1], t + rel_a[2])[cc]
    Yb <- soma_jan(O$CS, t + rel_b[1], t + rel_b[2])[cc] / soma_jan(O$CC, t + rel_b[1], t + rel_b[2])[cc]
    data.table(i = i, uc = cc, cnpj_c = base$un$cnpj[cc], uasg_c = base$un$uasg6[cc], dc = Yb - Ya)
  })
  cl <- rbindlist(lst)
  # conferência: a média recalculada tem de bater com a do motor
  chk <- cl[, .(m = mean(dc)), by = i]
  stopifnot(max(abs(chk$m - r$delta_controles[chk$i])) < 1e-8)
  r[, `:=`(i = .I, w = 1 / (ab[1] + ab[2] * h), uasg_t = base$un$uasg6[ui])]
  list(r = r, cl = cl, rotulo = rotulo)
}

tau_de <- function(x) with(x$r, sum(w * s * did) / sum(w))

variancia_if <- function(x, cluster = c("cnpj", "uasg")) {
  cluster <- match.arg(cluster)
  r <- x$r; cl <- x$cl
  tau <- tau_de(x); om <- r$w / sum(r$w)
  n_k <- cl[, .N, by = i][order(i)]$N
  ga <- if (cluster == "cnpj") r$cnpj else r$uasg_t
  gc_ <- if (cluster == "cnpj") cl$cnpj_c else cl$uasg_c
  et <- r$delta_tratada - r$delta_controles - r$s * tau
  psi_t <- om * r$s * et
  ec <- cl$dc - r$delta_controles[cl$i]
  psi_c <- -om[cl$i] * r$s[cl$i] * ec / n_k[cl$i]
  ps <- rowsum(c(psi_t, psi_c), c(ga, gc_))
  G <- nrow(ps)
  se <- sqrt(G / (G - 1) * sum(ps^2))
  # versão "só tratadas" (equivale ao CR1 da 1ª versão, com o mesmo G)
  ps_t <- rowsum(psi_t, ga); Gt <- nrow(ps_t)
  se_t <- sqrt(Gt / (Gt - 1) * sum(ps_t^2))
  data.table(tau = tau, ep_if = se, G_if = G, p_if = 2 * pt(-abs(tau / se), G - 1),
             ic_if_inf = tau - qt(.975, G - 1) * se, ic_if_sup = tau + qt(.975, G - 1) * se,
             ep_so_tratadas = se_t, G_tratadas = Gt, razao_ep = se / se_t)
}

# bootstrap conjunto de uma LISTA de contrastes (mesmas réplicas para todos)
boot_conjunto <- function(xs, B = 4999L, semente = SEMENTE, min_ctrl = 5L) {
  todos <- unique(unlist(lapply(xs, function(x) c(x$r$cnpj, x$cl$cnpj_c))))
  G <- length(todos)
  prep <- lapply(xs, function(x) list(
    gt = match(x$r$cnpj, todos), gc = match(x$cl$cnpj_c, todos), i = x$cl$i, dc = x$cl$dc,
    dt = x$r$delta_tratada, w = x$r$w, s = x$r$s, n = nrow(x$r)))
  set.seed(semente)
  out <- matrix(NA_real_, B, length(xs))
  for (b in seq_len(B)) {
    m <- tabulate(sample.int(G, G, replace = TRUE), G)
    for (j in seq_along(prep)) {
      p <- prep[[j]]
      mc <- m[p$gc]
      num <- as.vector(rowsum(mc * p$dc, p$i, reorder = TRUE)); den <- as.vector(rowsum(mc, p$i, reorder = TRUE))
      cnt <- as.vector(rowsum(as.numeric(mc > 0), p$i, reorder = TRUE))
      mt <- m[p$gt]
      ok <- mt > 0 & cnt >= min_ctrl
      if (!any(ok)) next
      did <- p$dt[ok] - num[ok] / den[ok]
      ww <- mt[ok] * p$w[ok]
      out[b, j] <- sum(ww * p$s[ok] * did) / sum(ww)
    }
  }
  attr(out, "G_uniao") <- G
  out
}

resumo_boot <- function(est, reps, rotulo = "") {
  reps <- reps[is.finite(reps)]
  se <- sd(reps)
  data.table(rotulo = rotulo, tau = est, ep_boot_conj = se,
             ic_perc_inf = unname(quantile(reps, .025)), ic_perc_sup = unname(quantile(reps, .975)),
             ic_basico_inf = 2 * est - unname(quantile(reps, .975)), ic_basico_sup = 2 * est - unname(quantile(reps, .025)),
             p_boot_conj = (sum(abs(reps - est) >= abs(est)) + 1) / (length(reps) + 1),
             p_normal = 2 * pnorm(-abs(est / se)), B_valido = length(reps))
}

# matriz de reutilização de controles (formato longo + resumos)
reutilizacao <- function(x, M0) {
  r <- x$r; cl <- x$cl
  long <- cl[, .(i, uasg_controle = uasg_c, cnpj_controle = cnpj_c)]
  long <- r[, .(i, uasg_tratada = uasg_t, cnpj_tratado = cnpj, mes = mes_txt(ti + M0 - 1L), s)][long, on = "i"]
  por_cnpj <- long[, .(eventos_como_controle = uniqueN(i), uasgs_controle = uniqueN(uasg_controle)), by = cnpj_controle]
  por_cnpj[, tambem_tratado := cnpj_controle %in% r$cnpj]
  # pares de eventos que compartilham ao menos um CNPJ de controle
  ev_cnpj <- unique(long[, .(i, cnpj_controle)])
  pares <- ev_cnpj[ev_cnpj, on = "cnpj_controle", allow.cartesian = TRUE][i < i.i, .(n_cnpj_comuns = .N), by = .(i, j = i.i)]
  nE <- nrow(r)
  pares <- r[, .(i, ti_i = ti)][pares, on = "i"][r[, .(j = i, ti_j = ti)], on = "j", nomatch = 0]
  resumo <- data.table(
    eventos = nE, cnpjs_tratados = uniqueN(r$cnpj), uasgs_controle = uniqueN(long$uasg_controle),
    cnpjs_controle = uniqueN(long$cnpj_controle), cnpjs_nos_dois_papeis = sum(por_cnpj$tambem_tratado),
    controles_por_evento_mediana = median(cl[, .N, by = i]$N),
    eventos_por_cnpj_controle_mediana = median(por_cnpj$eventos_como_controle),
    eventos_por_cnpj_controle_max = max(por_cnpj$eventos_como_controle),
    pares_de_eventos = nE * (nE - 1) / 2, pares_com_cnpj_controle_comum = nrow(pares),
    pct_pares_com_controle_comum = 100 * nrow(pares) / (nE * (nE - 1) / 2),
    pares_comuns_com_janelas_sobrepostas = pares[abs(ti_i - ti_j) < 12L, .N])
  list(long = long, por_cnpj = por_cnpj[order(-eventos_como_controle)], pares = pares, resumo = resumo)
}
