# =============================================================================
# A4_athey_levin_seira.R — replicação adaptada de Athey, Levin e Seira (2011),
# Fase 1 (associação; a fase estrutural não é feita)
#
# Unidade de decisão: a compra (pregão). Desfecho: índice de preço e do item
# (100·[ln P − ln referência do produto × trimestre nas outras UASGs]).
# 1. Logit do modo (AF = 1 × A = 0) na compra: PS1 = características da compra
#    (ln valor estimado, ln nº de itens, SRP, parcelas de material, médico,
#    sigilo, exclusiva ME/EPP; esfera, região, trimestre); PS2 = PS1 + histórico
#    da unidade nos 12 meses anteriores (porte e parcela de AF). AUC.
# 2. Suporte comum: escore em [0,1; 0,9].
# 3. MQO do índice em AF + covariáveis, com peso por item e por compra; com e sem
#    efeito fixo de UASG. EP CR1 por CNPJ.
# 4. Interações AF × covariáveis centradas.
# 5. Matching pelo escore (eq. 7 de ALS): vizinho mais próximo 1:1 no logit, com
#    calibre de 0,2 dp, por compra (MatchIt); ATT com EP por CNPJ.
# 6. Regressão mediana (quantreg) por compra.
# 7. Subamostra de compras com todos os itens decididos homologados.
# Período: abertura 2023-01 a 2026-03. Nota: notas_metodologicas/A4_athey_levin_seira.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
suppressPackageStartupMessages({ library(MatchIt); library(quantreg) })
abrir_log("A4_athey_levin_seira")
E <- "A4_athey_levin_seira"
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds"))
cp <- b$cp[modo %in% c("A", "AF") & !is.na(e) & !is.na(ti)]
m23 <- mes_num(as.IDate("2023-01-01")); m26 <- mes_num(as.IDate("2026-03-01"))
cp <- cp[mes_abe >= m23 & mes_abe <= m26]
co <- ler_trab("compras_base", c("numero_controle_pncp", "esfera_c", "regiao", "trim_abe", "valor_estimado_itens",
                                 "n_itens", "n_material", "n_decidido", "n_homologado"))
cp <- co[cp, on = "numero_controle_pncp"]
cp[, `:=`(AF = as.integer(modo == "AF"), lnv = log(pmax(fcoalesce(valor_estimado_itens, 1), 1)),
          v_aus = as.integer(is.na(valor_estimado_itens)), p_mat = n_material / pmax(n_itens, 1),
          todos_homol = n_decidido > 0 & n_homologado == n_decidido)]
# histórico da unidade nos 12 meses anteriores
cp[, `:=`(porte = log1p(soma_jan(b$modo_abe$CA, ti[1] - 12, ti[1] - 1)[ui] + soma_jan(b$modo_abe$CAF, ti[1] - 12, ti[1] - 1)[ui]),
          af_hist = { a <- soma_jan(b$modo_abe$CA, ti[1] - 12, ti[1] - 1)[ui]; f <- soma_jan(b$modo_abe$CAF, ti[1] - 12, ti[1] - 1)[ui]
                      fifelse(a + f > 0, f / (a + f), NA_real_) }), by = ti]
cp[, af_hist_aus := as.integer(is.na(af_hist))][is.na(af_hist), af_hist := 0]
cp[is.na(porte), porte := 0]
X1 <- c("lnv", "v_aus", "ln_itens", "srp", "p_mat", "medico", "sigilo", "exclusiva")
X2 <- c(X1, "porte", "af_hist", "af_hist_aus")
cp <- cp[complete.cases(cp[, c(X2, "esfera_c", "regiao", "trim_abe"), with = FALSE])]
msg("compras: ", nrow(cp), "; AF ", sum(cp$AF))
auc <- function(p, y) { r <- rank(p); n1 <- as.numeric(sum(y == 1)); n0 <- as.numeric(sum(y == 0)); (sum(r[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0) }
ps <- list()
for (nm in c("PS1", "PS2")) {
  X <- if (nm == "PS1") X1 else X2
  m <- feglm(as.formula(paste("AF ~", paste(X, collapse = "+"), "| esfera_c + regiao + trim_abe")), cp, family = binomial(), notes = FALSE)
  cp[obs(m), (nm) := fitted(m)]
  ps[[nm]] <- data.table(escore = nm, auc = auc(cp[[nm]][obs(m)], cp$AF[obs(m)]), n = nobs(m),
                         suporte_01_09 = cp[!is.na(get(nm)), mean(get(nm) >= .1 & get(nm) <= .9)])
}
salvar_csv(rbindlist(ps), E, "escores_auc_suporte")

# itens (peso por item) ligados às compras
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))[, .(numero_controle_pncp, e)]
res <- list()
for (nm in c("PS1", "PS2")) {
  X <- if (nm == "PS1") X1 else X2
  sup <- cp[!is.na(get(nm)) & get(nm) >= .1 & get(nm) <= .9]
  si <- sup[, c("numero_controle_pncp", "AF", "cnpj", "uasg6", "esfera_c", "regiao", "trim_abe", X, "n_e"), with = FALSE][it, on = "numero_controle_pncp", nomatch = 0]
  si[, w_compra := 1 / .N, by = numero_controle_pncp]
  fx <- paste(X, collapse = " + ")
  for (pe in c("item", "compra")) for (fe in c("sem", "UASG")) {
    f <- paste("e ~ AF +", fx, "| esfera_c + regiao + trim_abe", if (fe == "UASG") "+ uasg6" else "")
    m <- feols(as.formula(f), si, weights = if (pe == "compra") ~w_compra else NULL, cluster = ~cnpj, notes = FALSE, warn = FALSE)
    res[[length(res) + 1]] <- coef_tab(m, "AF", paste(nm, "MQO peso por", pe, "| FE UASG:", fe))
  }
  # subamostra: compras com todos os itens decididos homologados
  m <- feols(as.formula(paste("e ~ AF +", fx, "| esfera_c + regiao + trim_abe")), si[numero_controle_pncp %in% sup[todos_homol == TRUE, numero_controle_pncp]],
             cluster = ~cnpj, notes = FALSE, warn = FALSE)
  res[[length(res) + 1]] <- coef_tab(m, "AF", paste(nm, "MQO peso por item, compras 100% homologadas"))
  # interações AF × covariáveis centradas (por compra)
  sc <- copy(sup); for (v in X) set(sc, j = paste0(v, "_c"), value = sc[[v]] - mean(sc[[v]]))
  fi <- paste("e ~ AF * (", paste(paste0(X, "_c"), collapse = " + "), ") | esfera_c + regiao + trim_abe")
  mi <- feols(as.formula(fi), sc, cluster = ~cnpj, notes = FALSE, warn = FALSE)
  salvar_csv(coef_tab(mi, NULL, paste(nm, "interações"))[grepl("^AF", termo)], E, paste0("interacoes_", nm))
  # matching 1:1 no logit do escore, calibre 0,2 dp (por compra)
  sup[, lg := qlogis(get(nm))]
  mt <- matchit(AF ~ lg, data = as.data.frame(sup[, .(AF, lg, e, cnpj)]), method = "nearest", distance = sup$lg,
                caliper = 0.2, std.caliper = TRUE, replace = FALSE)
  md <- as.data.table(match.data(mt))
  mm <- feols(e ~ AF, md, weights = ~weights, cluster = ~cnpj)
  res[[length(res) + 1]] <- coef_tab(mm, "AF", paste(nm, "matching 1:1 no escore (ATT, por compra)"))[, pares := sum(md$AF)]
  # regressão mediana por compra
  set.seed(SEMENTE)
  sq <- if (nrow(sup) > 150000) sup[sample.int(.N, 150000)] else sup
  qr <- rq(as.formula(paste("e ~ AF +", fx)), tau = 0.5, data = sq, method = "fn")
  sq_ <- summary(qr, se = "boot", R = 200)
  res[[length(res) + 1]] <- data.table(modelo = paste(nm, "regressão mediana (por compra)"), termo = "AF",
                                       beta = coef(qr)["AF"], ep = sq_$coefficients["AF", 2], p = sq_$coefficients["AF", 4], n = nrow(sq))
}
tab <- rbindlist(res, fill = TRUE)
tab[, pct := pct(beta)]
salvar_csv(tab, E, "coeficientes")
fechar_log()
