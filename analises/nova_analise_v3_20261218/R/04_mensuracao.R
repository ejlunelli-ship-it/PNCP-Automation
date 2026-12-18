# =============================================================================
# 04_mensuracao.R — M3: C1 com índices de preço alternativos e contaminação da
# referência contemporânea. Mesmos eventos (evm) e pesos (a, b) da V2. Para cada
# índice: (A) amostra de eventos/controles da V2 fixa (só muda a medida) e
# (B) amostra que o próprio índice permite (muda medida e população).
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_indices.R")
abrir_log("04_mensuracao")
E <- "04_mensuracao"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0
un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB; evm <- pp$evm
ev_units <- unique(b$ev_abe$uasg6)

# ---------------------------------------------------------------------------
# 1. Índices por item e por compra
# ---------------------------------------------------------------------------
pr <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "produto", "uasg6", "cnpj", "modo", "trim_abe", "mes_abe", "lnP", "e", "e_bruto"))
pr <- checkpoint("indices_item", indices_item(pr, ev_units))
cols <- c("e", "e_mes", "e_cnpj", "e_med", "e_semev", "e_bruto", "e_c5", "e_tr", "e_win")
salvar_csv(pr[, lapply(.SD, function(v) sum(!is.na(v))), .SDcols = cols][, unidade := "itens com o índice"], E, "1_cobertura_indices_itens")
salvar_csv(as.data.table(cor(pr[, ..cols], use = "pairwise.complete.obs"), keep.rownames = "indice"), E, "1_correlacao_indices_itens")
cpi <- compras_indices(pr, cp, cols, b$T_out)
Om <- lapply(setNames(cols, cols), function(v) matrizes_desfecho(cpi[!is.na(ti) & ti >= 1 & ti <= T], v, un$ui, T))
stopifnot(abs(tau_de(contrastes(evm, Om$e, b, ab = AB)) - tau_de(x0)) < 1e-9)
rot <- c(e = "e V2 (base)", e_mes = "referência produto × mês", e_cnpj = "referência leave-one-CNPJ-out", e_med = "referência mediana das UASGs",
         e_semev = "referência sem UASGs com evento", e_bruto = "sem corte de extremos", e_c5 = "corte |e| ≤ 100·ln 5",
         e_tr = "truncado em ±300", e_win = "winsorizado p1/p99")
tab <- list()
for (v in cols) {
  xa <- contrastes(evm, Om[[v]], b, ab = AB, O_am = Om$e)
  tab[[length(tab) + 1]] <- resumo_x(xa, AB, paste0(rot[[v]], " | amostra V2"))[, `:=`(indice = v, amostra = "eventos e controles da V2")]
  if (v != "e") {
    xb <- contrastes(evm, Om[[v]], b, ab = AB)
    tab[[length(tab) + 1]] <- resumo_x(xb, AB, paste0(rot[[v]], " | amostra própria"))[, `:=`(indice = v, amostra = "própria do índice")]
  }
  msg("índice ", v, " feito")
}

# ---------------------------------------------------------------------------
# 2. Índices por evento: referência pré-evento fixa e composição fixa
# ---------------------------------------------------------------------------
pz <- pares_de(x0)
itn <- pr[modo %in% c("A", "AF"), .(numero_controle_pncp, produto, uasg6, lnP, e, mes_abe)]
itn <- cp[, .(numero_controle_pncp, ui, ti)][itn, on = "numero_controle_pncp", nomatch = 0][!is.na(ti) & ti >= 1 & ti <= b$T_out]
setkey(itn, ui)
jw <- pz[itn, on = c(u = "ui"), allow.cartesian = TRUE, nomatch = 0][ti >= t - 6 & ti <= t + 5]
jw[, meia := fifelse(ti < t, "pre", "pos")]
msg("itens × pares nas janelas: ", nrow(jw))
# (a) referência pré-evento: doadoras = UASGs fora do evento e sem evento detectado a ±6 meses
evu <- b$ev_abe[, .(ui, tev = ti)]
dn <- pr[, .(produto, uasg6, lnP, ti = mes_abe - b$M0 + 1L)][!is.na(lnP)]
dn[, ui := un$ui[match(uasg6, un$uasg6)]]
sdn <- dn[, .(S = sum(lnP), N = .N), by = .(produto, uasg6, ui, ti)]
refs <- rbindlist(lapply(seq_len(nrow(x0$r)), function(i) {
  t <- x0$r$ti[i]
  env <- c(x0$r$ui[i], x0$cl$uc[x0$cl$i == i])
  com_ev <- evu[abs(tev - t) <= 6, ui]
  z <- sdn[ti >= t - 6 & ti <= t - 1 & !(ui %in% c(env, com_ev))]
  z[, .(ref = sum(S) / sum(N), n = sum(N), U = uniqueN(uasg6)), by = produto][n >= 5 & U >= 3][, i := i]
}))
jp <- refs[jw, on = .(i, produto)]
jp[, v := 100 * (lnP - ref)]
jp[abs(v) > CORTE, v := NA_real_]
x_pre <- x_de_valores(x0, jp[, .(i, u, papel, meia, numero_controle_pncp, v)], "compra", base_un = un)
tab[[length(tab) + 1]] <- resumo_x(x_pre, AB, "referência fixada no semestre pré-evento (doadoras fora do evento)")[, `:=`(indice = "e_pre", amostra = "eventos da V2 com suporte pré")]
salvar_csv(data.table(eventos_com_referencia_pre = uniqueN(refs$i), produtos_evento_mediana = median(refs[, .N, by = i]$N),
                      itens_janela = nrow(jw), itens_com_ref_pre = jp[!is.na(ref), .N], pct_itens_com_ref_pre = 100 * jp[, mean(!is.na(ref))]),
           E, "2_suporte_referencia_pre")
# (b) composição fixa: só produtos comprados pela unidade nas duas meias janelas (peso por item)
jc <- jw[!is.na(e)]
dois <- unique(jc[, .(i, u, meia, produto)])[, .(nm = uniqueN(meia)), by = .(i, u, produto)][nm == 2L]
jc <- jc[dois, on = .(i, u, produto), nomatch = 0]
x_comp <- x_de_valores(x0, jc[, .(i, u, papel, meia, numero_controle_pncp, v = e)], "item", cmin_t = 2L, base_un = un)
tab[[length(tab) + 1]] <- resumo_x(x_comp, AB, "composição fixa (produtos nas duas meias janelas; peso por item)")[, `:=`(indice = "comp", amostra = "eventos da V2 com produtos comuns")]
# referência: o mesmo motor de pares com o e da V2, peso por compra (deve reproduzir τ da V2)
x_chk <- x_de_valores(x0, jw[, .(i, u, papel, meia, numero_controle_pncp, v = e)], "compra", cmin_t = 2L, base_un = un)
tab[[length(tab) + 1]] <- resumo_x(x_chk, AB, "motor de pares com e da V2 (conferência)")[, `:=`(indice = "e (pares)", amostra = "eventos e controles da V2")]
res <- rbindlist(tab, fill = TRUE)
salvar_csv(res, E, "3_C1_indices_alternativos")
msg(sprintf("conferência motor de pares: τ %.4f vs V2 %.4f", tau_de(x_chk), tau_de(x0)))

# ---------------------------------------------------------------------------
# 3. Contaminação da referência contemporânea (e V2) nas janelas das tratadas
# ---------------------------------------------------------------------------
pr[, cel_t := paste0(produto, "#", trim_abe)]
cel_don <- pr[!is.na(lnP), .(N = .N), by = .(cel_t, uasg6, cnpj)]
cel_don[, `:=`(com_evento = uasg6 %in% ev_units)]
tr_it <- jw[papel == "tratada" & !is.na(e)]
tr_it <- pr[, .(numero_controle_pncp, produto, trim_abe, cel_t)][tr_it, on = .(numero_controle_pncp, produto), mult = "first"]
tr_it[, uasg_t := un$uasg6[u]][, cnpj_t := un$cnpj[u]]
ctl_ev <- x0$cl[, .(i, uasg_c)]
cont <- rbindlist(lapply(split(tr_it, by = "i"), function(z) {
  i0 <- z$i[1]; ut <- z$uasg_t[1]; ct <- z$cnpj_t[1]
  cc <- ctl_ev[i == i0, uasg_c]
  dz <- cel_don[cel_t %in% unique(z$cel_t) & uasg6 != ut]
  dz <- dz[, .(N = sum(N), com_evento = any(com_evento), controle = uasg6[1] %in% cc, mesmo_cnpj = cnpj[1] == ct), by = .(cel_t, uasg6)]
  dz[, .(i = i0, itens_ref = sum(N), pct_ref_de_uasgs_com_evento = 100 * sum(N[com_evento]) / sum(N),
         pct_ref_de_controles_do_evento = 100 * sum(N[controle]) / sum(N),
         pct_ref_do_mesmo_cnpj = 100 * sum(N[mesmo_cnpj]) / sum(N),
         doadoras_efetivas_mediana = { h <- dz[, .(s2 = sum((N / sum(N))^2)), by = cel_t]; median(1 / h$s2) })]
}))
salvar_csv(cont, E, "4_contaminacao_referencia_por_evento")
salvar_csv(cont[, .(eventos = .N, pct_ref_com_evento_mediana = median(pct_ref_de_uasgs_com_evento), pct_ref_controles_mediana = median(pct_ref_de_controles_do_evento),
                    pct_ref_mesmo_cnpj_mediana = median(pct_ref_do_mesmo_cnpj), pct_ref_mesmo_cnpj_max = max(pct_ref_do_mesmo_cnpj),
                    doadoras_efetivas_mediana = median(doadoras_efetivas_mediana))], E, "4_contaminacao_resumo")
fechar_log()
