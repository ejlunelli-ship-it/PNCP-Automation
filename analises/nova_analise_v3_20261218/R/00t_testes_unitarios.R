# =============================================================================
# 00t_testes_unitarios.R — testes unitários e benchmark (sem testthat: stopifnot
# registrado em tabela). Saída: resultados/00t_testes/testes.csv; código 1 se falhar.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_indices.R")
abrir_log("00t_testes_unitarios")
E <- "00t_testes"
res <- list()
teste <- function(nome, expr) {
  ok <- tryCatch(isTRUE(expr), error = function(e) { msg("erro em ", nome, ": ", conditionMessage(e)); FALSE })
  res[[length(res) + 1L]] <<- data.table(teste = nome, ok = ok); msg(if (ok) "ok   " else "FALHA", " ", nome)
}

# 1. normalização de unidades (funções literais da V1) ---------------------------------
ex <- parse(file.path(RAIZ_V2, "R", "v1_referencia", "03_preparar.R"))
for (e in ex) { tx <- paste(deparse(e), collapse = ""); if (grepl("^(sem_acento|SINONIMOS|normalizar_unidade) <-", tx)) eval(e, globalenv()) }
teste("unidade: 'UN' → UNIDADE", normalizar_unidade("UN") == "UNIDADE")
teste("unidade: 'cx 100,00' → CAIXA 100", normalizar_unidade("cx 100,00") == "CAIXA 100")
teste("unidade: '0,50 L' → 0.5 LITRO", normalizar_unidade("0,50 L") == "0.5 LITRO")
teste("unidade: grandezas não convertidas (1000 ML ≠ 1 L)", normalizar_unidade("1000 ML") != normalizar_unidade("1 L"))
teste("unidade: acentos ('Frasco' com acento omitido igual)", normalizar_unidade("ampôla") == normalizar_unidade("AMPOLA"))

# 2. sinais do efeito -------------------------------------------------------------------------
mk <- function(dt_t, s) list(r = data.table(i = 1L, s = s, cnpj = "A", uasg_t = "u1", delta_tratada = dt_t, delta_controles = 0, did = dt_t, w = 1, h = 1),
                             cl = data.table(i = 1L, uc = 1:5, cnpj_c = paste0("C", 1:5), uasg_c = paste0("c", 1:5), dc = 0))
teste("sinal: A→AF com preço subindo 10 → τ = +10 (AF mais caro)", tau_de(mk(10, 1L)) == 10)
teste("sinal: AF→A com preço caindo 10 → τ = +10 (AF mais caro)", tau_de(mk(-10, -1L)) == 10)
two <- list(r = rbind(mk(10, 1L)$r, mk(-6, -1L)$r[, i := 2L]), cl = rbind(mk(10, 1L)$cl, mk(-6, -1L)$cl[, i := 2L]))
teste("sinal: média ponderada com sinais", abs(tau_de(two) - 8) < 1e-12)

# 3. índices: referência leave-out e o e da V1 ---------------------------------------------------
set.seed(1); CC <- rep(c("a", "b"), c(9, 6)); GG <- c(1, 1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 4, 5, 5); XX <- rnorm(15)
bf <- sapply(seq_along(XX), function(i) mean(XX[CC == CC[i] & GG != GG[i]]))
teste("ref_loo = média bruta das outras UASGs", max(abs(ref_loo(CC, GG, XX, 1, 1) - bf)) < 1e-12)
mu <- data.table(cel = CC, g = GG, x = XX)[, .(m = mean(x)), by = .(cel, g)]
bm <- sapply(seq_along(XX), function(i) median(mu[cel == CC[i] & g != GG[i], m]))
teste("ref_mediana_loo = mediana bruta das médias das outras UASGs", max(abs(ref_mediana_loo(CC, GG, XX, 1, 1) - bm)) < 1e-12)
pr <- ler_trab("preco", c("produto", "trim_abe", "uasg6", "lnP", "e", "e_bruto"))
pr[, cel_t := paste0(produto, "#", trim_abe)]
ee <- 100 * (pr$lnP - ref_loo(pr$cel_t, pr$uasg6, pr$lnP))
teste("índice e da V1 recalculado (e_bruto) em 3,4 mi de itens", isTRUE(all.equal(ee, pr$e_bruto, tolerance = 1e-10)))
teste("corte |e| ≤ 100 ln 10 aplicado como na V1", identical(is.na(pr$e), is.na(pr$e_bruto) | abs(pr$e_bruto) > CORTE))
rm(pr); gc(FALSE)

# 4. bootstrap escalar/vetorial ------------------------------------------------------------------
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); un <- b$un; cp <- b$cp; T <- b$T; AB <- pp$AB
Oe <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "e", un$ui, T)
x0 <- contrastes(pp$evm, Oe, b, ab = AB)
b1 <- boot_conjunto(list(x0), B = 50L, semente = 7L); b2 <- boot_conjunto(list(x0, x0), B = 50L, semente = 7L)
teste("bootstrap conjunto: vetorial = escalar coluna a coluna", isTRUE(all.equal(b1[, 1], b2[, 1])) && isTRUE(all.equal(b2[, 1], b2[, 2])))
teste("bootstrap conjunto: determinístico com a semente", isTRUE(all.equal(b1[, 1], boot_conjunto(list(x0), B = 50L, semente = 7L)[, 1])))
rb <- resumo_boot(1, c(-1, 0, 2, 3)); teste("resumo_boot: p centrado (#|r−est| ≥ |est| + 1)/(n + 1)", abs(rb$p_boot_conj - (4 + 1) / 5) < 1e-12)
ifv <- variancia_if(x0)
teste("IF só tratadas = CR1 da V1 (mesmo G)", abs(ifv$ep_so_tratadas - agregar(x0$r[, .(did, s, cnpj, h)], AB, B = 0L)$ep * 1) / ifv$ep_so_tratadas < 0.02)

# 5. seleção de controles -----------------------------------------------------------------------
k <- 1L; ev <- pp$evm[k]; t <- ev$ti; cc <- x0$cl[i == 1L, uc]
aP <- soma_jan(b$modo_abe$CA, t - 6, t - 1); fP <- soma_jan(b$modo_abe$CAF, t - 6, t - 1)
aQ <- soma_jan(b$modo_abe$CA, t, t + 5); fQ <- soma_jan(b$modo_abe$CAF, t, t + 5)
shP <- (fP / (aP + fP))[cc]; shQ <- (fQ / (aQ + fQ))[cc]
est <- if (ev$s == 1L) all(shP <= .10 & shQ <= .10) else all(shP >= .90 & shQ >= .90)
teste("controles: estáveis no modo de partida nas duas meias janelas", est)
teste("controles: mesma esfera", all(un$esfera[cc] == ev$esfera))
teste("controles: ≥ 2 compras com índice por meia janela", all(soma_jan(Oe$CC, t - 6, t - 1)[cc] >= 2 & soma_jan(Oe$CC, t, t + 5)[cc] >= 2))
teste("controles: sem evento próprio a < 6 meses", !any(b$prox_abe[cc, t]))
teste("controles: tratada não está entre os controles", !(ev$ui %in% cc))

# 6. chaves de junção: motor de pares (itens → compras → unidades) reproduz o motor da V1 -------------
it <- ler_trab("preco", c("numero_controle_pncp", "modo", "e"))[modo %in% c("A", "AF")]
it <- cp[, .(numero_controle_pncp, ui, ti)][it, on = "numero_controle_pncp", nomatch = 0][!is.na(ti) & ti >= 1 & ti <= b$T_out]
pz <- pares_de(x0); setkey(it, ui)
jw <- pz[it, on = c(u = "ui"), allow.cartesian = TRUE, nomatch = 0][ti >= t - 6 & ti <= t + 5][, meia := fifelse(ti < t, "pre", "pos")]
xp <- x_de_valores(x0, jw[, .(i, u, papel, meia, numero_controle_pncp, v = e)], "compra", base_un = un)
teste("junções: τ pelo motor de pares = τ da V2", abs(tau_de(xp) - tau_de(x0)) < 1e-9)
teste("junções: mesmos eventos e controles", nrow(xp$r) == nrow(x0$r) && nrow(xp$cl) == nrow(x0$cl))

# 7. benchmark da V2 ---------------------------------------------------------------------------------
v2 <- ler_res_v2("P1_C1_diagnosticos", "A_estimativas_inferencias.csv")
teste("benchmark V2: τ_AF = −2,4321 (arquivo da V2)", abs(tau_de(x0) - v2$tau[1]) < 1e-9)
teste("benchmark V2: 158 eventos, 87 CNPJs", nrow(x0$r) == 158L && uniqueN(x0$r$cnpj) == 87L)

tt <- rbindlist(res)
salvar_csv(tt, E, "testes")
fechar_log()
if (!all(tt$ok)) quit(status = 1L)
