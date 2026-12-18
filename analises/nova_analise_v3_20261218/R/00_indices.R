# =============================================================================
# 00_indices.R — índices de preço alternativos e o C1 com cada um deles.
#
# Índices por item (referência leave-out, como a V1, salvo indicação):
#   e        V2: 100·(ln P − média de ln P das outras UASGs no produto × trimestre)
#   e_mes    referência no produto × MÊS
#   e_cnpj   leave-one-CNPJ-out (exclui todas as UASGs do mesmo órgão)
#   e_med    mediana das médias por UASG das outras UASGs (log-mediana)
#   e_semev  referência sem UASGs que tiveram qualquer evento detectado
#   extremos: e_bruto (sem corte), e_c5 (|e| ≤ 100 ln 5), e_tr (±300), e_win (p1/p99)
# Índices por evento (dependem do evento, ver c1_pares()):
#   e_pre    referência fixada no semestre PRÉ-evento, doadoras fora do evento
#   comp     composição fixa: só produtos comprados nas duas meias janelas
# Toda referência exige ≥ 5 itens de ≥ 3 doadoras; corte |e| ≤ 100 ln 10, exceto
# nas variantes de extremos.
# =============================================================================
CORTE <- 100 * log(10)

ref_loo <- function(cel, grp, x, min_itens = 5L, min_grp = 3L, doador = rep(TRUE, length(x))) {
  # média de x na célula sem o grupo do próprio item; só doadores entram na referência
  tmp <- data.table(cel = cel, g = grp, x = x, d = doador)
  c1 <- tmp[d == TRUE & !is.na(x), .(S = sum(x), N = .N, U = uniqueN(g)), by = cel]
  c2 <- tmp[d == TRUE & !is.na(x), .(Su = sum(x), Nu = .N), by = .(cel, g)]
  k <- tmp[, .(cel, g)]
  k <- c1[k, on = "cel"]; k <- c2[k, on = .(cel, g)]
  k[is.na(Su), `:=`(Su = 0, Nu = 0L)]
  own_in <- k$Nu > 0
  ref <- (k$S - k$Su) / (k$N - k$Nu)
  u_out <- k$U - as.integer(own_in)
  ref[is.na(k$N) | (k$N - k$Nu) < min_itens | u_out < min_grp] <- NA_real_
  ref
}

ref_mediana_loo <- function(cel, grp, x, min_itens = 5L, min_grp = 3L) {
  # mediana, entre as OUTRAS UASGs da célula, das médias de x por UASG
  tmp <- data.table(cel = cel, g = grp, x = x)[!is.na(x)]
  mu <- tmp[, .(m = mean(x), n = .N), by = .(cel, g)]
  setorder(mu, cel, m)
  mu[, `:=`(U = .N, N = sum(n), r = seq_len(.N)), by = cel]
  # mediana de (U−1) valores sem o de posição r, a partir do vetor ordenado da célula
  mu[, med_sem := {                      # fórmula fechada sobre o vetor ordenado (sem laço)
    U1 <- .N; n <- U1 - 1L; j <- seq_len(U1)
    kth <- function(k) ifelse(k < j, m[pmin(k, U1)], m[pmin(k + 1L, U1)])
    if (n < 1L) rep(NA_real_, U1) else if (n %% 2L == 1L) kth((n + 1L) %/% 2L) else (kth(n %/% 2L) + kth(n %/% 2L + 1L)) / 2
  }, by = cel]
  mu[(U - 1L) < min_grp | (N - n) < min_itens, med_sem := NA_real_]
  k <- data.table(cel = cel, g = grp)
  mu[k, on = .(cel, g), med_sem]
}

indices_item <- function(pr, ev_units) {
  # pr: preço A/AF/FA com lnP, e, e_bruto, produto, trim_abe, mes_abe, uasg6, cnpj
  pr[, `:=`(cel_t = paste0(produto, "#", trim_abe), cel_m = paste0(produto, "#", mes_abe))]
  corta <- function(v) fifelse(abs(v) <= CORTE, v, NA_real_)
  pr[, e_mes := corta(100 * (lnP - ref_loo(cel_m, uasg6, lnP)))]
  pr[, e_cnpj := corta(100 * (lnP - ref_loo(cel_t, cnpj, lnP)))]
  pr[, e_med := corta(100 * (lnP - ref_mediana_loo(cel_t, uasg6, lnP)))]
  pr[, e_semev := corta(100 * (lnP - ref_loo(cel_t, uasg6, lnP, doador = !(uasg6 %in% ev_units))))]
  q <- quantile(pr$e_bruto, c(.01, .99), na.rm = TRUE)
  pr[, `:=`(e_c5 = fifelse(abs(e_bruto) <= 100 * log(5), e_bruto, NA_real_),
            e_tr = pmax(pmin(e_bruto, 300), -300), e_win = pmax(pmin(e_bruto, q[2]), q[1]))]
  attr(pr, "winsor") <- q
  pr
}

# média por compra de cada índice e junção à tabela de compras do C1
compras_indices <- function(pr, cp, cols, T_out) {
  z <- pr[modo %in% c("A", "AF"), lapply(.SD, function(v) if (all(is.na(v))) NA_real_ else mean(v, na.rm = TRUE)),
          by = numero_controle_pncp, .SDcols = cols]
  out <- z[cp[, .(numero_controle_pncp, ui, ti)], on = "numero_controle_pncp"]
  out[is.na(ti) | ti < 1 | ti > T_out, (cols) := NA]   # desfechos de preço só até 2026-03 (como a V1)
  out
}

# resumo de inferência de um contraste (todas as inferências lado a lado)
resumo_x <- function(x, AB, rotulo, B = 4999L, semente = SEMENTE) {
  if (is.null(x) || !nrow(x$r)) return(data.table(rotulo = rotulo, eventos = 0L))
  r <- x$r
  a <- agregar(r[, .(did, s, cnpj, h)], AB, "precisao", B = 0L)
  iff <- variancia_if(x, "cnpj")
  bc <- boot_conjunto(list(x), B = B, semente = semente)
  rb <- resumo_boot(tau_de(x), bc[, 1])
  data.table(rotulo = rotulo, tau = tau_de(x), eventos = nrow(r), eventos_in = sum(r$s == 1L), eventos_out = sum(r$s == -1L),
             cnpjs = uniqueN(r$cnpj), uasgs_controle = uniqueN(x$cl$uc), g_efetivo = a$g_efetivo,
             ep_cr1 = a$ep, ic_cr1_inf = a$ic_inf, ic_cr1_sup = a$ic_sup, p_cr1 = a$p,
             ep_if = iff$ep_if, G_if = iff$G_if, ic_if_inf = iff$ic_if_inf, ic_if_sup = iff$ic_if_sup, p_if = iff$p_if,
             ep_boot = rb$ep_boot_conj, ic_boot_inf = rb$ic_perc_inf, ic_boot_sup = rb$ic_perc_sup, p_boot = rb$p_boot_conj,
             B = rb$B_valido, semente = semente)
}

# ---------------------------------------------------------------------------
# Índices por evento: pares (evento, unidade) e Δ recalculado
# ---------------------------------------------------------------------------
# x0: contraste da V2 (eventos e controles); itens: A/AF com ui, ti, numero_controle_pncp, produto, lnP, e, mes_abe
# valor_fun(itens_do_par, i) devolve o valor do item (v) para o par; agreg = "compra" ou "item"
pares_de <- function(x0) rbind(x0$r[, .(i, u = ui, t = ti, papel = "tratada")],
                               x0$cl[, .(i, u = uc, papel = "controle")][x0$r[, .(i, t = ti)], on = "i"])

x_de_valores <- function(x0, pv, agreg = c("compra", "item"), cmin_t = 2L, min_ctrl = 5L, base_un) {
  # pv: data.table(i, u, papel, meia ("pre"/"pos"), numero_controle_pncp, v)
  agreg <- match.arg(agreg)
  pv <- pv[!is.na(v)]
  if (agreg == "compra") {
    pc <- pv[, .(v = mean(v)), by = .(i, u, papel, meia, numero_controle_pncp)]
    du <- pc[, .(y = mean(v), n = .N), by = .(i, u, papel, meia)]
  } else du <- pv[, .(y = mean(v), n = uniqueN(numero_controle_pncp)), by = .(i, u, papel, meia)]
  w <- dcast(du, i + u + papel ~ meia, value.var = c("y", "n"))
  for (cc in c("y_pre", "y_pos", "n_pre", "n_pos")) if (!cc %in% names(w)) w[, (cc) := NA]
  w <- w[!is.na(y_pre) & !is.na(y_pos)]
  w[, d := y_pos - y_pre]
  tr <- w[papel == "tratada" & n_pre >= cmin_t & n_pos >= cmin_t]
  ct <- w[papel == "controle"]
  nct <- ct[, .N, by = i][N >= min_ctrl]
  ok <- intersect(tr$i, nct$i)
  r <- x0$r[i %in% ok]
  if (!nrow(r)) return(NULL)
  r <- tr[, .(i, d_t = d)][r, on = "i"]
  cl <- ct[i %in% ok, .(i, uc = u, dc = d)]
  mc <- cl[, .(m = mean(dc)), by = i]
  r <- mc[r, on = "i"]
  r[, `:=`(delta_tratada = d_t, delta_controles = m, did = d_t - m)][, c("d_t", "m") := NULL]
  mp <- setNames(seq_len(nrow(r)), r$i)
  cl[, i := mp[as.character(i)]]; r[, i := .I]
  cl[, `:=`(cnpj_c = base_un$cnpj[uc], uasg_c = base_un$uasg6[uc])]
  list(r = r, cl = cl)
}
