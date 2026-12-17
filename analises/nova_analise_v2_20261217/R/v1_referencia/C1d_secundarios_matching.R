# =============================================================================
# C1d_secundarios_matching.R — estudo de eventos: secundários, limites de Lee,
# heterogeneidade; e matching de itens (só descritivo).
#
# Secundários (mesmos eventos e controles do principal; Holm na família):
#   sucesso (homologados/decididos), fracassado, deserto, prazo ln(1 + dias da
#   abertura ao resultado), desconto 1 − P/R (não sigiloso), fornecedor novo.
# Limites de Lee (2009): apara a fração |Δs|/s do lado com mais sucesso (pós da
#   tratada se Δs > 0; senão pré), no topo e na base de e, e recalcula o DiD.
# Heterogeneidade (exploratória): competição esperada na pré-janela da tratada
#   (corte na mediana dos eventos); esfera federal × não federal.
# Matching de itens (descritivo): itens com índice, abertura 2023-01 a 2026-03;
#   tratamento = compra em AF; MQO, AIPW-ATT (logit, sobreposição [0,1; 0,9]),
#   balanceamento por entropia; EP por CNPJ e bootstrap de escores; balanço em
#   eR; Γ de Rosenbaum (pares no mesmo produto × trimestre, UASGs diferentes,
#   vizinho no logit do escore, calibre 0,2 dp); Cinelli–Hazlett (RV e limites
#   com confundidores 1×, 2×, 3× o porte, o estimado passado e a competição).
# Nota: notas_metodologicas/C1_eventos_uasg.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R")
suppressPackageStartupMessages({ library(WeightIt); library(sensemakr); library(rbounds) })
abrir_log("C1d_secundarios_matching")
E <- "C1_eventos_uasg"
b <- readRDS(file.path(DIR_TRAB, "c1_base.rds")); pp <- readRDS(file.path(DIR_TRAB, "c1_principal.rds"))
un <- b$un; cp <- b$cp; T <- b$T; T_out <- b$T_out
r0 <- pp$r0; evm <- pp$evm; AB <- pp$AB
O <- function(y) { z <- cp[!is.na(ti) & ti >= 1 & ti <= T]; matrizes_desfecho(z, y, un$ui, T) }
Oe <- O("e")

# ---------------------------------------------------------------------------
# Secundários
# ---------------------------------------------------------------------------
sec <- rbindlist(lapply(c("sucesso", "fracassado", "deserto", "prazo", "desconto", "fornecedor_novo"), function(y)
  agregar(did_eventos(evm, O(y), b$modo_abe, un, b$prox_abe, O_am = Oe), AB, rotulo = y, B = 1999L)))
sec[, p_holm := holm(p)]
salvar_csv(sec, E, "secundarios")

# ---------------------------------------------------------------------------
# Limites de Lee
# ---------------------------------------------------------------------------
ds <- sec[rotulo == "sucesso", tau]                           # DiD do sucesso (p.p., efeito do AF)
s_base <- cp[!is.na(sucesso) & !is.na(e), mean(sucesso)]
frac <- min(0.5, abs(ds) / s_base)
lee <- function(lado_topo) {
  rbindlist(lapply(seq_len(nrow(r0)), function(k) {
    u <- r0$ui[k]; t <- r0$ti[k]
    z <- cp[ui == u & !is.na(e) & ti >= t - 6 & ti <= t + 5, .(e, pos = ti >= t)]
    lado <- if ((ds * r0$s[k]) > 0) TRUE else FALSE           # lado com mais sucesso
    zz <- z[pos == lado]; n_c <- floor(frac * nrow(zz))
    if (n_c > 0 && nrow(zz) - n_c >= 1) {
      o <- order(zz$e, decreasing = lado_topo); zz <- zz[-o[seq_len(n_c)]]
    }
    z2 <- rbind(z[pos != lado], zz)
    d_t <- z2[pos == TRUE, mean(e)] - z2[pos == FALSE, mean(e)]
    data.table(k = k, s = r0$s[k], cnpj = r0$cnpj[k], h = r0$h[k], did = d_t - r0$delta_controles[k])
  }))
}
leeb <- rbind(agregar(lee(TRUE), AB, rotulo = "Lee: apara o topo", B = 1999L),
              agregar(lee(FALSE), AB, rotulo = "Lee: apara a base", B = 1999L), fill = TRUE)
leeb[, `:=`(fracao_aparada = frac, did_sucesso = ds)]
salvar_csv(leeb, E, "limites_de_lee")

# ---------------------------------------------------------------------------
# Heterogeneidade
# ---------------------------------------------------------------------------
Oc <- O("comp_esp")
r0[, comp_pre := mapply(function(u, t) soma_jan(Oc$CS, t - 6, t - 1)[u] / soma_jan(Oc$CC, t - 6, t - 1)[u], ui, ti)]
med <- median(r0$comp_pre, na.rm = TRUE)
het <- rbind(agregar(r0[comp_pre <= med], AB, rotulo = "competição esperada ≤ mediana", B = 1999L),
             agregar(r0[comp_pre > med], AB, rotulo = "competição esperada > mediana", B = 1999L),
             agregar(r0[esfera == "F"], AB, rotulo = "esfera federal", B = 1999L),
             agregar(r0[esfera != "F"], AB, rotulo = "esfera não federal", B = 1999L), fill = TRUE)
salvar_csv(het, E, "heterogeneidade")

# ---------------------------------------------------------------------------
# Matching de itens (descritivo)
# ---------------------------------------------------------------------------
it <- readRDS(file.path(DIR_TRAB, "c1_itens.rds"))
it <- cp[, .(numero_controle_pncp, ui, ti, cnpj)][it, on = "numero_controle_pncp"]
m23 <- mes_num(as.IDate("2023-01-01")); m26 <- mes_num(as.IDate("2026-03-01"))
it <- it[mes_abe >= m23 & mes_abe <= m26 & !is.na(ui)]
it[, AF := as.integer(modo == "AF")]
it[, `:=`(exclusiva = as.integer(beneficio == "exclusiva"), medico = as.integer(classe %/% 100L == 65L),
          mes_ano = mes_abe %% 12L, ano = mes_abe %/% 12L, sigilo = fcoalesce(sigilo, 0L))]
# covariáveis do comprador nos 12 meses anteriores (matrizes UASG × mês)
O_eR <- O("eR")
it[, `:=`(porte = log1p(soma_jan(b$modo_abe$CA, ti[1] - 12, ti[1] - 1)[ui] + soma_jan(b$modo_abe$CAF, ti[1] - 12, ti[1] - 1)[ui]),
          eR_passado = (soma_jan(O_eR$CS, ti[1] - 12, ti[1] - 1) / soma_jan(O_eR$CC, ti[1] - 12, ti[1] - 1))[ui],
          e_passado = (soma_jan(Oe$CS, ti[1] - 12, ti[1] - 1) / soma_jan(Oe$CC, ti[1] - 12, ti[1] - 1))[ui]), by = ti]
it <- un[, .(ui, esfera, regiao)][it, on = "ui"]
X <- c("eq", "srp", "exclusiva", "sigilo", "comp_esp", "nivel_mercado", "medico", "porte", "eR_passado")
mm <- it[complete.cases(it[, c("e", "eR", X), with = FALSE])]
mm[, `:=`(fmes = factor(mes_ano), fano = factor(ano), fesf = factor(esfera), freg = factor(regiao))]
msg("matching de itens: ", nrow(mm), " itens; AF ", sum(mm$AF))
fx <- paste(X, collapse = " + ")
fac <- "fmes + fano + fesf + freg"
desc <- list()
# MQO
ols <- feols(as.formula(paste("e ~ AF +", fx, "|", fac)), mm, cluster = ~cnpj)
desc$ols <- coef_tab(ols, "AF", "MQO")
olsB <- feols(as.formula(paste("e ~ AF +", fx, "+ e_passado |", fac)), mm[!is.na(e_passado)], cluster = ~cnpj)
desc$olsB <- coef_tab(olsB, "AF", "MQO variante B (com preço passado da unidade)")
# escore de propensão (logit) e AIPW-ATT
ps <- feglm(as.formula(paste("AF ~", fx, "|", fac)), mm, family = binomial(), notes = FALSE)
mm[, p := predict(ps, newdata = mm)]
sob <- mm[p >= 0.1 & p <= 0.9]
aipw_att <- function(d, y) {
  m0 <- feols(as.formula(paste(y, "~", fx, "|", fac)), d[AF == 0], notes = FALSE, warn = FALSE)
  mu0 <- predict(m0, newdata = d)
  ok <- is.finite(mu0); d <- d[ok]; mu0 <- mu0[ok]
  w <- d$p / (1 - d$p)
  n1 <- sum(d$AF)
  psi <- (d$AF * (d[[y]] - mu0) - (1 - d$AF) * w * (d[[y]] - mu0))
  tau <- sum(psi) / n1
  sc <- rowsum((psi - d$AF * tau) / n1, d$cnpj); G <- nrow(sc)
  se <- sqrt(G / (G - 1) * sum(sc^2))
  bt <- wcr(list(y = psi / mean(d$AF), x = rep(1, nrow(d)), w = rep(1, nrow(d)), cl = d$cnpj), B = 1999L, ic = FALSE)
  data.table(modelo = paste("AIPW-ATT", y), beta = tau, ep = se, p = 2 * pt(-abs(tau / se), G - 1),
             ic_inf = tau - qt(.975, G - 1) * se, ic_sup = tau + qt(.975, G - 1) * se, n = nrow(d), p_bootstrap = bt$p_wcr)
}
desc$aipw <- aipw_att(sob, "e")
desc$aipw_bal <- aipw_att(sob, "eR")                 # teste de balanço
# balanceamento por entropia (médias), na região de sobreposição
eb <- weightit(as.formula(paste("AF ~", fx)), data = sob, method = "ebal", estimand = "ATT")
sob[, w_eb := eb$weights]
ebm <- feols(e ~ AF, sob, weights = ~w_eb, cluster = ~cnpj)
desc$ebal <- coef_tab(ebm, "AF", "balanceamento por entropia")
desc$ebal_bal <- coef_tab(feols(eR ~ AF, sob, weights = ~w_eb, cluster = ~cnpj), "AF", "balanceamento por entropia — balanço eR")
desc <- rbindlist(desc, fill = TRUE)
desc[, `:=`(fracao_AF_com_suporte = sob[AF == 1, .N] / mm[AF == 1, .N])]
salvar_csv(desc, E, "matching_itens_descritivo")
# Γ de Rosenbaum: pares no mesmo produto × trimestre, UASGs diferentes, vizinho no logit
mm[, lg := qlogis(pmin(pmax(p, 1e-6), 1 - 1e-6))]
cal <- 0.2 * sd(mm$lg)
pares <- mm[, {
  tr <- which(AF == 1); co <- which(AF == 0)
  if (!length(tr) || !length(co)) NULL else {
    j <- vapply(tr, function(i) { ok <- co[uasg6[co] != uasg6[i]]
      if (!length(ok)) NA_integer_ else { d <- abs(lg[ok] - lg[i]); if (min(d) <= cal) ok[which.min(d)] else NA_integer_ } }, integer(1))
    v <- !is.na(j)
    if (!any(v)) NULL else list(e1 = e[tr[v]], e0 = e[j[v]])
  }
}, by = .(produto, trim_abe)]
# psens testa, unilateralmente, "1º argumento > 2º". O AF tem índice MENOR; por isso o teste
# é preço do Aberto (controle) > preço do AF (tratado): p-valores-limite para cada Γ.
ros <- tryCatch(as.data.table(psens(pares$e0, pares$e1, Gamma = 2, GammaInc = 0.05)$bounds), error = function(e) data.table(erro = conditionMessage(e)))
ros[, pares := nrow(pares)]
salvar_csv(ros, E, "rosenbaum_gamma")
# Cinelli–Hazlett no MQO (com dummies explícitas, sem efeitos fixos absorvidos)
set.seed(SEMENTE)
sub <- if (nrow(mm) > 4e5) mm[sample.int(.N, 4e5)] else mm       # subamostra fixa (memória de 8 GB)
lmf <- lm(as.formula(paste("e ~ AF +", fx, "+", fac)), data = sub)
sm <- sensemakr(lmf, treatment = "AF", benchmark_covariates = c("porte", "eR_passado", "comp_esp"), kd = 1:3)
salvar_csv(as.data.table(sm$sensitivity_stats), E, "cinelli_hazlett_estatisticas")
salvar_csv(as.data.table(sm$bounds), E, "cinelli_hazlett_limites")
# limites de Lee da diferença bruta (homologação AF × A entre os itens decididos não se observa aqui:
# a amostra é de preços; reporta-se a fração com índice por modo como diagnóstico de seleção)
salvar_csv(it[, .(itens = .N, com_covariaveis = sum(complete.cases(.SD))), by = AF, .SDcols = X], E, "matching_itens_cobertura")
fechar_log()
