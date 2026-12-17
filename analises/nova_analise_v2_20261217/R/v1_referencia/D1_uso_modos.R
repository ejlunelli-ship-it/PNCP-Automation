# =============================================================================
# D1_uso_modos.R — uso dos modos Aberto-Fechado (AF) e Fechado-Aberto (FA)
#
# Unidade de análise: a compra (o modo é escolhido por compra).
# Amostra: Pregão Eletrônico, modos A, AF e FA, publicação 2022-11 a 2026-10,
# as duas fontes (Compras.gov.br e demais plataformas do PNCP).
# Parte 1 — tendência (T1, T2 principal, T3; semestres; decomposição FHK).
# Parte 2 — associação (A1 perfil; A2 dentro da unidade; A3 R²; A4 categorias;
# A5 concentração).
# Inferência: CR1 por CNPJ do órgão; Holm na família T2 × {AF, FA} × {fontes}.
# Nota: notas_metodologicas/D1_uso_modos.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R")
abrir_log("D1_uso_modos")
E <- "D1_uso_modos"

co <- ler_trab("compras_base")
co <- co[modo %in% c("A", "AF", "FA") & !is.na(mes_pub) &
         mes_pub >= mes_num(as.IDate("2022-11-01")) & mes_pub <= mes_num(as.IDate("2026-10-01"))]
co[, `:=`(AF = 100 * (modo == "AF"), FA = 100 * (modo == "FA"))]          # em p.p.
co[, t := (mes_pub - mes_num(as.IDate("2022-11-01"))) / 12]                # anos desde 2022-11
co[, mes_ano := mes_pub %% 12L + 1L]
co[, semestre := sprintf("%dS%d", mes_pub %/% 12L, (mes_pub %% 12L) %/% 6L + 1L)]
co[, fonte_r := fifelse(fonte == "dados_abertos", "comprasgov", "outras")]
# variáveis da compra
co[, lnv := fifelse(!is.na(valor_estimado_itens) & valor_estimado_itens > 0, log(valor_estimado_itens), 0)]
co[, v_ausente := as.integer(is.na(valor_estimado_itens) | valor_estimado_itens <= 0)]
co[, lnn := log(pmax(n_itens, 1L))]
for (v in c("material", "maior_desconto", "exclusiva", "cota", "sigiloso"))
  set(co, j = paste0("p_", v), value = co[[paste0("n_", v)]] / pmax(co$n_itens, 1L))
co[is.na(n_itens), c("p_material", "p_maior_desconto", "p_exclusiva", "p_cota", "p_sigiloso") := NA_real_]
co[, srp := as.integer(srp)]
co[, judiciario := as.integer(poder %in% c("J", "Judiciário"))]
co[, legislativo := as.integer(poder %in% c("L", "Legislativo"))]
top_plat <- co[fonte_r == "outras", .N, by = plataforma][order(-N)][1:12, plataforma]
co[, plat := fifelse(fonte_r == "comprasgov", "Compras.gov.br", fifelse(plataforma %in% top_plat, plataforma, "outras plataformas"))]
co[, regiao := fcoalesce(regiao, "ignorada")]
msg("compras na amostra: ", nrow(co))
salvar_csv(co[, .(compras = .N, AF = mean(AF), FA = mean(FA), unidades = uniqueN(unidade), cnpjs = uniqueN(cnpj)),
              by = .(fonte_r, ano = mes_pub %/% 12L)][order(fonte_r, ano)], E, "descritivas_fonte_ano")
salvar_csv(co[, .(compras = .N, AF = mean(AF), FA = mean(FA)), by = .(fonte_r, mes = mes_txt(mes_pub))][order(fonte_r, mes)],
           E, "serie_mensal")

CTRL <- c("srp", "lnv", "v_ausente", "lnn", "p_material", "p_maior_desconto", "p_exclusiva", "p_cota", "p_sigiloso")
est <- function(f, d, rot) {
  m <- feols(f, d, cluster = ~cnpj, fixef.rm = "singletons", warn = FALSE, notes = FALSE)
  coef_tab(m, NULL, rot)[, `:=`(r2 = r2(m, "r2"), r2_aj = r2(m, "ar2"), r2_within = tryCatch(r2(m, "wr2"), error = function(e) NA))]
}

# ---------------------------------------------------------------------------
# Parte 1 — tendência
# ---------------------------------------------------------------------------
tend <- list()
for (fr in c("comprasgov", "outras", "juntas")) {
  d <- if (fr == "juntas") co else co[fonte_r == fr]
  for (y in c("AF", "FA")) {
    tend[[length(tend) + 1]] <- est(as.formula(paste(y, "~ t | mes_ano")), d, paste(fr, y, "T1"))
    tend[[length(tend) + 1]] <- est(as.formula(paste(y, "~ t | mes_ano + unidade")), d, paste(fr, y, "T2"))
    tend[[length(tend) + 1]] <- est(as.formula(paste(y, "~ t +", paste(CTRL, collapse = "+"), "| mes_ano + unidade + plat")),
                                    d[complete.cases(d[, ..CTRL])], paste(fr, y, "T3"))
  }
}
tend <- rbindlist(tend)[termo == "t"]
tend[, c("fonte", "y", "espec") := tstrsplit(modelo, " ")]
fam <- tend[espec == "T2" & fonte != "juntas"]
fam[, p_holm := holm(p)]
tend <- fam[, .(modelo, p_holm)][tend, on = "modelo"]
salvar_csv(tend, E, "tendencia_T1_T2_T3")

sem <- rbindlist(lapply(c("comprasgov", "outras"), function(fr) rbindlist(lapply(c("AF", "FA"), function(y) {
  d <- co[fonte_r == fr]; d[, semestre := relevel(factor(semestre), ref = "2023S1")]
  est(as.formula(paste(y, "~ i(semestre, ref = '2023S1') | mes_ano + unidade")), d, paste(fr, y))
}))))
salvar_csv(sem, E, "tendencia_semestres_T2")

# decomposição Foster–Haltiwanger–Krizan da mudança da parcela 2023 → 2025
fhk <- rbindlist(lapply(c("comprasgov", "outras"), function(fr) rbindlist(lapply(c("AF", "FA"), function(y) {
  d <- co[fonte_r == fr & (mes_pub %/% 12L) %in% c(2023L, 2025L), .(n = .N, s = mean(get(y)) / 100),
          by = .(unidade, ano = mes_pub %/% 12L)]
  d[, w := n / sum(n), by = ano]
  a0 <- d[ano == 2023L]; a1 <- d[ano == 2025L]
  S0 <- sum(a0$w * a0$s); S1 <- sum(a1$w * a1$s)
  m <- merge(a0, a1, by = "unidade", suffixes = c("0", "1"))
  ent <- a1[!unidade %in% a0$unidade]; sai <- a0[!unidade %in% a1$unidade]
  data.table(fonte = fr, y = y, S2023 = 100 * S0, S2025 = 100 * S1, variacao = 100 * (S1 - S0),
             dentro = 100 * sum(m$w0 * (m$s1 - m$s0)), entre = 100 * sum((m$w1 - m$w0) * (m$s0 - S0)),
             cruzado = 100 * sum((m$w1 - m$w0) * (m$s1 - m$s0)), entrada = 100 * sum(ent$w * (ent$s - S0)),
             saida = -100 * sum(sai$w * (sai$s - S0)), unidades_continuas = nrow(m),
             entrantes = nrow(ent), saintes = nrow(sai))
}))))
salvar_csv(fhk, E, "decomposicao_fhk_2023_2025")

# ---------------------------------------------------------------------------
# Parte 2 — associação
# ---------------------------------------------------------------------------
co[, esfera_f := relevel(factor(esfera_c), ref = "M")]
co[, regiao_f := relevel(factor(regiao), ref = "SE")]
co[, plat_f := relevel(factor(plat), ref = "Compras.gov.br")]
d2 <- co[complete.cases(co[, ..CTRL])]
a1 <- rbindlist(lapply(c("AF", "FA"), function(y) {
  r <- est(as.formula(paste(y, "~ esfera_f + judiciario + legislativo + regiao_f + plat_f +",
                            paste(CTRL, collapse = "+"), "| mes_pub")), d2, paste("A1", y))
  r[, p_holm := holm(p)]
}))
salvar_csv(a1, E, "A1_perfil_todas_fontes")

a2 <- rbindlist(lapply(c("comprasgov", "outras"), function(fr) rbindlist(lapply(c("AF", "FA"), function(y) {
  r <- est(as.formula(paste(y, "~", paste(CTRL, collapse = "+"), "| unidade + mes_pub")), d2[fonte_r == fr],
           paste("A2", fr, y))
  r[, p_holm := holm(p)]
}))))
salvar_csv(a2, E, "A2_dentro_da_unidade")

# categoria da compra (Compras.gov.br): classe CATMAT (material) ou grupo CATSER (serviço) mais frequente
it <- ler_trab("itens_base", c("numero_controle_pncp", "material", "classe", "catmat", "uasg6",
                               "cnpj", "modo", "mes_pub", "decidido", "id"))
it <- ler_itens(c("id", "codigo_grupo"))[it, on = "id"]     # grupo CATSER (serviços), direto das partes extraídas
it <- it[modo %in% c("A", "AF", "FA")]
it[, categoria := fifelse(material, paste0("M", classe), paste0("S", codigo_grupo))]
catc <- it[!is.na(classe) | !is.na(codigo_grupo), .N, by = .(numero_controle_pncp, categoria)][
  order(numero_controle_pncp, -N, categoria)][, .SD[1], by = numero_controle_pncp]
co <- catc[, .(numero_controle_pncp, categoria)][co, on = "numero_controle_pncp"]
cg <- co[fonte_r == "comprasgov"]

r2s <- function(d, y, fes) rbindlist(lapply(names(fes), function(nm) {
  m <- feols(as.formula(paste(y, "~ 1 |", fes[[nm]])), d, fixef.rm = "none", warn = FALSE, notes = FALSE)
  data.table(y = y, efeitos_fixos = nm, n = nobs(m), r2 = r2(m, "r2"), r2_aj = r2(m, "ar2"))
}))
fes_cg <- list(mes = "mes_pub", unidade = "unidade", orgao = "cnpj", categoria = "categoria",
               `unidade+mes` = "unidade + mes_pub", `unidade+categoria` = "unidade + categoria",
               `orgao+categoria` = "cnpj + categoria", `unidade+categoria+mes` = "unidade + categoria + mes_pub")
fes_out <- list(mes = "mes_pub", unidade = "unidade", orgao = "cnpj", plataforma = "plat",
                `unidade+mes` = "unidade + mes_pub", `plataforma+mes` = "plat + mes_pub")
a3 <- rbind(
  rbindlist(lapply(c("AF", "FA"), function(y) r2s(cg[!is.na(categoria)], y, fes_cg)))[, fonte := "comprasgov (compra)"],
  rbindlist(lapply(c("AF", "FA"), function(y) r2s(co[fonte_r == "outras"], y, fes_out)))[, fonte := "outras (compra)"])
# nível de item no Compras.gov.br, 2023-01 a 2026-06 (itens decididos)
iti <- it[decidido == TRUE & mes_pub >= mes_num(as.IDate("2023-01-01")) & mes_pub <= mes_num(as.IDate("2026-06-01")) &
          !is.na(catmat)]
iti[, `:=`(AF = 100 * (modo == "AF"), FA = 100 * (modo == "FA"))]
fes_it <- list(uasg = "uasg6", catmat = "catmat", `uasg+catmat` = "uasg6 + catmat", `uasg^catmat` = "uasg6^catmat")
a3 <- rbind(a3, rbindlist(lapply(c("AF", "FA"), function(y) r2s(iti, y, fes_it)))[, fonte := "comprasgov (item decidido, 2023-01 a 2026-06)"])
salvar_csv(a3, E, "A3_r2_por_dimensao")
rm(iti); gc(FALSE)

# A4 — categorias associadas, dentro da unidade e do mês
a4 <- rbindlist(lapply(c("AF", "FA"), function(y) {
  d <- cg[!is.na(categoria)]
  m <- feols(as.formula(paste(y, "~ 1 | unidade + mes_pub")), d, fixef.rm = "singletons", warn = FALSE, notes = FALSE)
  d <- d[obs(m)][, r := resid(m)]
  eleg <- d[, .(compras = .N, unidades = uniqueN(unidade)), by = categoria][compras >= 300 & unidades >= 30]
  rbindlist(lapply(eleg$categoria, function(cg_) {
    mm <- feols(r ~ 1, d[categoria == cg_], cluster = ~cnpj, notes = FALSE)
    data.table(y = y, categoria = cg_, efeito = coef(mm)[1] - mean(d$r), ep = se(mm)[1],
               p = pvalue(mm)[1], compras = nobs(mm), unidades = d[categoria == cg_, uniqueN(unidade)],
               parcela_bruta = d[categoria == cg_, mean(get(y))])
  }))[, p_holm := holm(p)]
}))
# rótulo: descrição mais frequente nos itens da categoria
dsc <- ler_itens(c("id", "descricao_resumida"), desc = TRUE)
rot <- dsc[it[, .(id, categoria)], on = "id"][categoria %in% a4$categoria & !is.na(descricao_resumida),
          .N, by = .(categoria, descricao_resumida)][order(categoria, -N)][, .(rotulo = paste(head(descricao_resumida, 3), collapse = " | ")), by = categoria]
rm(dsc); gc(FALSE)
a4 <- rot[a4, on = "categoria"]
salvar_csv(a4[order(y, -abs(efeito))], E, "A4_categorias_dentro_unidade")

# A5 — concentração nas unidades
a5u <- co[, .(compras = .N, AF = mean(AF), FA = mean(FA), plat = plat[1], fonte_r = fonte_r[1]), by = unidade][compras >= 20]
a5 <- rbindlist(lapply(c("AF", "FA"), function(y) {
  v <- a5u[[y]]
  data.table(y = y, unidades_20mais = nrow(a5u), media = mean(v), mediana = median(v),
             p10 = quantile(v, .1), p90 = quantile(v, .9), quase_so_A = mean(v < 5),
             quase_so_modo = mean(v > 95), misto = mean(v >= 5 & v <= 95))
}))
salvar_csv(a5, E, "A5_concentracao_unidades")
fa_u <- co[modo == "FA", .N, by = unidade][order(-N)]
salvar_csv(data.table(top10 = sum(head(fa_u$N, 10)) / sum(fa_u$N), top50 = sum(head(fa_u$N, 50)) / sum(fa_u$N),
                      compras_fa = sum(fa_u$N)), E, "A5_parcela_FA_top_unidades")
salvar_csv(co[, .(compras = .N, AF = mean(AF), FA = mean(FA)), by = plat][order(-compras)], E, "A5_por_plataforma")
fechar_log()
