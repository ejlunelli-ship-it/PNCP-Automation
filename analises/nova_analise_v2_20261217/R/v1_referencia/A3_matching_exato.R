# =============================================================================
# A3_matching_exato.R — pareamento exato Aberto × Aberto-Fechado (associação)
#
# Itens de material, Menor preço, homologados, A e AF, Compras.gov.br.
# Estrato exato: CNPJ + UASG + produto (CATMAT × unidade) + período de abertura
# (mês = principal; trimestre e ano = variantes) + SRP + benefício + faixa log2
# da quantidade prevista (amplitude fator 2). Só estratos com A e AF.
# Pesos: AF = 1; A = n_AF/n_A no estrato (alvo = média entre os AF retidos, ATT).
# Regressão ponderada: y ~ AF + ln q + dia no período | estrato; EP CR1 por CNPJ,
# t(G−1); duas vias CNPJ+CATMAT; bootstrap de órgãos (999) mantendo pesos.
# Desfechos primários (Holm nos dois): desconto 100·(1 − P/R) (R > 0, sigilo = 0)
# e 100·ln P (igual, no estrato, a ln(P/mediana histórica), pois a mediana é
# constante no estrato e cancela).
# Secundários: situação atual (homologado; fracassado/deserto; em andamento) entre
# os itens elegíveis antes do preço, com o mesmo pareamento.
# Variante anual por sigilo (s0, s1), como no matching anual com sigilo.
# Nota: notas_metodologicas/A3_matching_exato.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
abrir_log("A3_matching_exato")
E <- "A3_matching_exato"
FIM <- as.IDate("2026-04-30")     # CATMAT censurado depois de 17/04/2026

it <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "modo", "uasg6", "uasg_item", "cnpj", "catmat",
                               "produto", "material", "menor_preco", "grupo", "homol", "fracassado", "deserto",
                               "situacao_item", "P", "R", "sigilo", "srp", "beneficio", "quantidade", "d_abe",
                               "mes_abe", "trim_abe", "ano_abe", "d_res"))
it <- it[modo %in% c("A", "AF") & material & menor_preco & !grupo & !is.na(produto) & !is.na(uasg6) & !is.na(cnpj) &
         d_abe >= as.IDate("2022-11-01") & d_abe <= FIM & quantidade > 0 & !is.na(srp)]
# UASG do item diferente da UASG da compra: excluído (identidade do comprador)
it[, uasg_item6 := fifelse(grepl("^[0-9]+$", uasg_item), sprintf("%06d", as.integer(uasg_item)), NA_character_)]
it <- it[is.na(uasg_item6) | uasg_item6 == uasg6]
it[, AF := as.integer(modo == "AF")]
it[, faixa_q := floor(log2(quantidade))]
it[, lnq := log(quantidade)]
msg("itens elegíveis (antes do preço): ", nrow(it))

dois_bracos <- function(z) unique(z[, .(estrato, AF)])[, .N, by = estrato][N == 2, estrato]
parear <- function(d, per, extra = character(), deslocar = FALSE) {
  d <- copy(d)
  if (deslocar) d[, faixa_q := floor(log2(quantidade) + 0.5)]
  cols <- c("cnpj", "uasg6", "produto", per, "srp", "beneficio", "faixa_q", extra)
  d[, estrato := do.call(paste, c(.SD, sep = "#")), .SDcols = cols]
  d[, `:=`(nA = sum(AF == 0), nAF = sum(AF == 1)), by = estrato]
  d <- d[nA > 0 & nAF > 0]
  d[, w := fifelse(AF == 1, 1, nAF / nA)]
  inicio <- switch(per, mes_abe = d$mes_abe, trim_abe = d$trim_abe, ano_abe = d$ano_abe)
  d[, dia := as.integer(d_abe) - ave(as.integer(d_abe), estrato, FUN = min)]
  d
}
estimar <- function(d, y, rot, cl = ~cnpj, boot = FALSE) {
  x <- d[!is.na(get(y))]
  x <- x[estrato %in% dois_bracos(x)]
  if (!nrow(x)) return(data.table(modelo = rot, desfecho = y))
  m <- feols(as.formula(paste(y, "~ AF + lnq + dia | estrato")), x, weights = ~w, cluster = cl, notes = FALSE, warn = FALSE)
  ct <- coef_tab(m, "AF", rot)
  ct[, `:=`(desfecho = y, itens_AF = x[AF == 1, .N], itens_A = x[AF == 0, .N], estratos = uniqueN(x$estrato),
            cnpjs = uniqueN(x$cnpj), cnpj_top_parcela_AF = x[AF == 1, max(table(cnpj)) / .N],
            g_efetivo = { r <- residualizar(x[obs(m)], y, "AF", "estrato", c("lnq", "dia"), "w", "cnpj"); g_efetivo(r) })]
  if (boot) {
    f <- function(z) { z <- z[estrato %in% dois_bracos(z)]
      mm <- tryCatch(feols(as.formula(paste(y, "~ AF + lnq + dia | estrato")), z, weights = ~w, notes = FALSE, warn = FALSE),
                     error = function(e) NULL)
      if (is.null(mm)) NA_real_ else unname(coef(mm)["AF"]) }
    reps <- boot_cluster(x, "cnpj", f, B = 999L)
    ct <- cbind(ct, as.data.table(t(ic_boot(ct$beta, reps[, 1]))))
  }
  ct
}

it[, lnP100 := fifelse(!is.na(P), 100 * log(P), NA_real_)]
it[, desconto := fifelse(homol & !is.na(P) & !is.na(R) & sigilo == 0 & !is.na(d_res) & d_res >= d_abe, 100 * (1 - P / R), NA_real_)]
it[!(homol & !is.na(d_res) & d_res >= d_abe), lnP100 := NA_real_]
it[, `:=`(s_homol = 100 * homol, s_frac_des = 100 * (fracassado | deserto),
          s_andamento = 100 * (situacao_item == "Em andamento"))]

res <- list(); dg <- list()
pm <- parear(it, "mes_abe")
dg$mensal <- list(itens_AF_elegiveis = it[AF == 1, .N], itens_AF_pareados = pm[AF == 1, .N],
                  retencao_AF = pm[AF == 1, .N] / it[AF == 1, .N], estratos = uniqueN(pm$estrato), cnpjs = uniqueN(pm$cnpj))
for (y in c("desconto", "lnP100")) res[[length(res) + 1]] <- estimar(pm, y, "mensal principal", boot = TRUE)
pr_fam <- rbindlist(res)[, p_holm := holm(p)]
res <- list(pr_fam)
for (y in c("desconto", "lnP100")) {
  res[[length(res) + 1]] <- estimar(pm, y, "mensal duas vias CNPJ+CATMAT", cl = ~cnpj + catmat)
  res[[length(res) + 1]] <- estimar(parear(it, "trim_abe"), y, "trimestral")
  res[[length(res) + 1]] <- estimar(parear(it, "mes_abe", deslocar = TRUE), y, "mensal faixa q deslocada")
  res[[length(res) + 1]] <- estimar(parear(it[d_abe <= as.IDate("2025-12-11")], "mes_abe"), y, "mensal ≥ 365 dias de observação")
  pw <- copy(pm); pw[, (y) := { v <- get(y); q <- quantile(v, c(.01, .99), na.rm = TRUE); pmin(pmax(v, q[1]), q[2]) }]
  res[[length(res) + 1]] <- estimar(pw, y, "mensal winsorizado 1/99")
}
pc <- copy(pm); pc[desconto < -100 | desconto > 99, desconto := NA_real_]
res[[length(res) + 1]] <- estimar(pc, "desconto", "mensal desconto cortado em [−100, 99]")
# secundários: situação atual
for (y in c("s_homol", "s_frac_des", "s_andamento")) res[[length(res) + 1]] <- estimar(pm, y, "mensal situação (secundário)")
# variante anual por sigilo
for (s in 0:1) {
  pa_ <- parear(it[sigilo == s], "ano_abe")
  dg[[paste0("anual_s", s)]] <- list(itens_AF_pareados = pa_[AF == 1, .N], estratos = uniqueN(pa_$estrato), cnpjs = uniqueN(pa_$cnpj))
  for (y in c("desconto", "lnP100")) {
    if (s == 1 && y == "desconto") next
    res[[length(res) + 1]] <- estimar(pa_, y, paste0("anual s", s), boot = TRUE)
  }
}
tab <- rbindlist(res, fill = TRUE)
tab[, pct := fifelse(desfecho == "lnP100", pct(beta), NA_real_)]
salvar_csv(tab, E, "coeficientes")
salvar_json(dg, E, "suporte")
# balanço (padronizado) no mensal: ln q e dia, ponderado
bal <- pm[, .(lnq = weighted.mean(lnq, w), dia = weighted.mean(dia, w), srp = weighted.mean(srp, w)), by = AF]
salvar_csv(bal, E, "balanco_mensal")
salvar_csv(pm[AF == 1, .N, by = cnpj][order(-N)][, parcela := N / sum(N)][1:20], E, "concentracao_orgaos_AF")
fechar_log()
