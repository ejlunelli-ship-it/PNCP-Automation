# =============================================================================
# A1_testes_medias.R — diferenças de médias padronizadas Aberto × Aberto-Fechado
#
# Elegibilidade: a do painel (00_amostras.R), só modos A e AF (alvos e doadores).
# Desfechos: A = 100·ln P; B = desconto 100·(1 − P/R) (R > 0, sigilo = 0);
#            C = P/M em nível, M = mediana produto×período×UF das medianas por
#            compra de OUTROS CNPJs (≥ 5 compras, ≥ 2 CNPJs).
# Estratos: produto × mês × UF (mensal) e produto × ano × UF (anual, separado
# por sigilo: s0 não sigiloso, s1 sigiloso). Só estratos com os dois modos.
# Média padronizada = média simples das médias de estrato (peso igual por
# estrato; peso total igual aos dois modos dentro do estrato). Δ = AF − A.
# Inferência principal: MQP com efeito fixo de estrato, AF e pesos 1/n_estrato×modo
# (= Δ padronizado), EP em duas vias CNPJ e CATMAT, t(min G − 1).
# Complementar: bootstrap por CNPJ (1.999 réplicas) nas especificações principais;
# em C a referência M fica fixa (condicional; desvio declarado).
# Holm nos três desfechos de cada trio. Sensibilidades mensais: (1) estrato com
# SRP, benefício e faixa de quantidade (fator 2); (2) todas as classes; (3)
# interseção das elegibilidades; (4) winsorização 1/99 por produto.
# Nota: notas_metodologicas/A1_testes_medias.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_amostras.R"); source("R/00_fatores.R")
abrir_log("A1_testes_medias")
E <- "A1_testes_medias"

pr <- ler_trab("preco")
base <- list(prioritarias = amostra_painel("prioritarias", c("A", "AF"), pr = pr),
             todas = amostra_painel("todas", c("A", "AF"), pr = pr))
rm(pr); gc(FALSE)

# referência M (leave-CNPJ-out) por produto × período × UF
add_M <- function(d, per) {
  pc <- d[, .(pm = median(P)), by = c("produto", per, "uf", "cnpj", "numero_controle_pncp")]
  # mediana leave-one-CNPJ-out exata (mediana_sem, testada em testes/teste_mediana_leave_out.R)
  ref <- pc[, { m <- mediana_sem(pm, cnpj, min_itens = 5L, min_cnpj = 2L); .(cnpj = names(m), M = unname(m)) },
            by = c("produto", per, "uf")]
  d <- ref[d, on = c("produto", per, "uf", "cnpj")]
  d[, C := P / M]
  d
}

prep <- function(d, per) {
  d <- copy(d)
  d[, A := lnP100]
  d[, B := fifelse(sigilo == 0 & !is.na(R), desconto, NA_real_)]
  d <- add_M(d, per)
  d[, faixa_q := floor(log2(quantidade))]
  d
}

# Δ padronizado e inferência em duas vias
testar <- function(d, y, estr, rot) {
  x <- d[!is.na(get(y)) & !is.na(uf)]
  x[, estrato := do.call(paste, c(.SD, sep = "#")), .SDcols = estr]
  ok <- unique(x[, .(estrato, AF)])[, .N, by = estrato][N == 2, estrato]
  x <- x[estrato %in% ok]
  if (!nrow(x)) return(data.table(modelo = rot, desfecho = y, estratos = 0))
  x[, w := 1 / .N, by = .(estrato, AF)]
  sm <- x[, .(m = mean(get(y))), by = .(estrato, AF)]
  mA <- sm[AF == 0, mean(m)]; mAF <- sm[AF == 1, mean(m)]
  m <- feols(as.formula(paste(y, "~ AF | estrato")), x, weights = ~w, cluster = ~cnpj + catmat, notes = FALSE, warn = FALSE)
  ct <- coef_tab(m, "AF", rot)
  ct[, `:=`(desfecho = y, media_A = mA, media_AF = mAF, delta = mAF - mA, estratos = length(ok),
            itens_A = x[AF == 0, .N], itens_AF = x[AF == 1, .N], cnpj_A = x[AF == 0, uniqueN(cnpj)],
            cnpj_AF = x[AF == 1, uniqueN(cnpj)], compras = uniqueN(x$numero_controle_pncp),
            produtos = uniqueN(x$produto), mediana_A = x[AF == 0, median(get(y))], mediana_AF = x[AF == 1, median(get(y))],
            dp_A = x[AF == 0, sd(get(y))], dp_AF = x[AF == 1, sd(get(y))])]
  if (y == "A") ct[, pct_geom := pct(delta)]
  if (y == "C") ct[, var_rel_medias := mAF / mA - 1]
  attr(ct, "dados") <- x
  ct
}

# bootstrap por CNPJ: reamostra órgãos; estratos que perdem um braço saem da réplica
boot_delta <- function(x, y, B = 1999L) {
  # réplica vetorizada: somas por estrato × braço com rowsum (sem agrupar por .SD)
  set.seed(20261117L)
  sm <- x[, .(s = sum(get(y)), n = .N), by = .(cnpj, estrato, AF)]
  cj <- unique(sm$cnpj); G <- length(cj); k <- match(sm$cnpj, cj)
  e <- match(sm$estrato, unique(sm$estrato))
  i1 <- as.numeric(sm$AF == 1); i0 <- 1 - i1
  reps <- vapply(seq_len(B), function(b) {
    m <- tabulate(sample.int(G, G, TRUE), G)[k]
    S1 <- rowsum(sm$s * m * i1, e)[, 1]; N1 <- rowsum(sm$n * m * i1, e)[, 1]
    S0 <- rowsum(sm$s * m * i0, e)[, 1]; N0 <- rowsum(sm$n * m * i0, e)[, 1]
    ok <- N1 > 0 & N0 > 0
    mean(S1[ok] / N1[ok]) - mean(S0[ok] / N0[ok])
  }, numeric(1))
  list(reps = reps)
}

res <- list(); boots <- list()
for (cl in c("prioritarias", "todas")) {
  msg("classes ", cl, ": preparando referências M")
  dm <- prep(base[[cl]], "mes_abe")
  da <- prep(base[[cl]], "ano_abe")
  if (cl == "prioritarias") {
    # mensal principal + sensibilidades 1, 3, 4
    for (y in c("A", "B", "C")) {
      msg("mensal principal, desfecho ", y)
      t1 <- testar(dm, y, c("produto", "mes_abe", "uf"), "mensal principal")
      res[[length(res) + 1]] <- t1
      x <- attr(t1, "dados")
      if (!is.null(x)) { bb <- boot_delta(x, y)$reps
        boots[[length(boots) + 1]] <- data.table(modelo = "mensal principal", desfecho = y, t(ic_boot(t1$delta, bb))) }
      res[[length(res) + 1]] <- testar(dm, y, c("produto", "mes_abe", "uf", "srp", "beneficio", "faixa_q"), "mensal sens1 SRP+benefício+faixa q")
      dw <- copy(dm); dw[, (y) := { v <- get(y); q <- quantile(v, c(.01, .99), na.rm = TRUE); pmin(pmax(v, q[1]), q[2]) }, by = produto]
      res[[length(res) + 1]] <- testar(dw, y, c("produto", "mes_abe", "uf"), "mensal sens4 winsorizado"); rm(dw)
    }
    inter <- dm[!is.na(A) & !is.na(B) & !is.na(C)]
    for (y in c("A", "B", "C")) res[[length(res) + 1]] <- testar(inter, y, c("produto", "mes_abe", "uf"), "mensal sens3 interseção")
    # anual por sigilo
    for (s in 0:1) for (y in c("A", "B", "C")) {
      if (s == 1 && y == "B") next      # desconto não existe com orçamento sigiloso
      t1 <- testar(da[sigilo == s], y, c("produto", "ano_abe", "uf"), paste0("anual s", s, " principal"))
      res[[length(res) + 1]] <- t1
      x <- attr(t1, "dados")
      if (!is.null(x)) { bb <- boot_delta(x, y)$reps
        boots[[length(boots) + 1]] <- data.table(modelo = paste0("anual s", s, " principal"), desfecho = y, t(ic_boot(t1$delta, bb))) }
      res[[length(res) + 1]] <- testar(da[sigilo == s], y, c("produto", "ano_abe", "uf", "srp", "beneficio", "faixa_q"),
                                       paste0("anual s", s, " sens1 SRP+benefício+faixa q"))
    }
    for (y in c("A", "B", "C")) res[[length(res) + 1]] <- testar(da, y, c("produto", "ano_abe", "uf"), "anual sem separar sigilo")
  } else {
    for (y in c("A", "B", "C")) res[[length(res) + 1]] <- testar(dm, y, c("produto", "mes_abe", "uf"), "mensal sens2 todas as classes")
    for (s in 0:1) for (y in c("A", "B", "C")) {
      if (s == 1 && y == "B") next
      res[[length(res) + 1]] <- testar(da[sigilo == s], y, c("produto", "ano_abe", "uf"), paste0("anual s", s, " todas as classes"))
    }
  }
  rm(dm, da); gc(FALSE)
}
tab <- rbindlist(lapply(res, function(r) { attr(r, "dados") <- NULL; r }), fill = TRUE)
tab[, p_holm_trio := { pp <- p; pp[is.na(pp)] <- 1; holm(c(pp, rep(1, 3 - length(pp))))[seq_along(pp)] }, by = modelo]
salvar_csv(tab, E, "diferencas_padronizadas")
salvar_csv(rbindlist(boots, fill = TRUE), E, "bootstrap_cnpj_principais")
fechar_log()
