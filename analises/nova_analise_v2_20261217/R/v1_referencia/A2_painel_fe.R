# =============================================================================
# A2_painel_fe.R — painel com efeitos fixos: ln(preço) em AF e FA (associação)
#
# Modelo principal (classes prioritárias):
#   100·ln P = β_AF·AF + β_FA·FA + FE(CNPJ×produto) + FE(produto×mês de abertura)
#              + γ·ln(quantidade) + SRP + benefício + UF + erro
# MQO por item. EP CR1 por CNPJ, t(G−1); sensibilidade em duas vias (CNPJ, CATMAT);
# bootstrap de escores restrito por CNPJ (Webb, B = 9.999) no principal.
# Hipótese principal: β_AF no preço. FA e demais desfechos são exploratórios.
# Sensibilidades: sem FA; comprador UASG×produto; produto×trimestre; todas as
# classes; + CNPJ×ano; ln q quadrático; peso igual por compra; até 2025-12;
# winsorização 1/99 por produto; sem o órgão e sem o produto de maior
# participação na variação do AF; mesma amostra CNPJ e CNPJ+UASG; lead do modo.
# Secundários: desconto (p.p.), ln R e ln P na amostra do desconto; ln(P/M) com
# M = mediana produto×mês×UF de outras CNPJs (≥ 5 compras, ≥ 2 CNPJs).
# Diagnósticos: suporte, trocas de modo, concentração (G*), pesos negativos.
# Nota: notas_metodologicas/A2_painel_fe.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_amostras.R"); source("R/00_fatores.R")
abrir_log("A2_painel_fe")
E <- "A2_painel_fe"

pr <- ler_trab("preco")
d <- amostra_painel("prioritarias", pr = pr)
salvar_json(attr(d, "funil"), E, "funil_prioritarias")
msg("amostra principal: ", nrow(d), " itens")
d[, ben := factor(beneficio)]
d[, peso_compra := 1 / .N, by = numero_controle_pncp]

CTRL <- "lnq + srp + ben + uf"
FE0 <- "cnpj^produto + produto^mes_abe"
est <- function(f, dd, rot, cl = ~cnpj, w = NULL) {
  m <- feols(as.formula(f), dd, cluster = cl, weights = w, fixef.rm = "singletons", warn = FALSE, notes = FALSE)
  r <- coef_tab(m, c("AF", "FA"), rot)
  r[, G := uniqueN(dd$cnpj[obs(m)])]
  list(m = m, r = r)
}

res <- list()
p0 <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d, "principal")
res$principal <- p0$r
# bootstrap de escores e G* no principal
r_af <- residualizar(d[obs(p0$m)], "lnP100", "AF", c("cnpj^produto", "produto^mes_abe", "ben", "uf"),
                     c("FA", "lnq", "srp"), NULL, "cnpj")
msg(sprintf("conferência FWL: β principal %.4f; β residualizado %.4f", coef(p0$m)["AF"],
            sum(r_af$x * r_af$y) / sum(r_af$x^2)))
w_af <- wcr(r_af, B = 9999L)
salvar_csv(w_af, E, "principal_bootstrap_AF")
res$duas_vias <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d, "duas vias CNPJ+CATMAT", ~cnpj + catmat)$r

# sensibilidades
res$sem_FA      <- est(paste("lnP100 ~ AF +", CTRL, "|", FE0), d[modo != "FA"], "sem FA")$r
res$uasg_prod   <- est(paste("lnP100 ~ AF + FA +", CTRL, "| uasg6^produto + produto^mes_abe"), d, "UASG×produto")$r
res$prod_trim   <- est(paste("lnP100 ~ AF + FA +", CTRL, "| cnpj^produto + produto^trim_abe"), d, "produto×trimestre")$r
res$cnpj_ano    <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0, "+ cnpj^ano_abe"), d, "+ CNPJ×ano")$r
res$lnq2        <- est(paste("lnP100 ~ AF + FA + I(lnq^2) +", CTRL, "|", FE0), d, "ln q quadrático")$r
res$peso_compra <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d, "peso igual por compra", w = ~peso_compra)$r
res$ate_2025    <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d[d_abe <= as.IDate("2025-12-31")], "até 2025-12")$r
d[, lnP100_w := { q <- quantile(lnP100, c(.01, .99)); pmin(pmax(lnP100, q[1]), q[2]) }, by = produto]
res$winsor      <- est(paste("lnP100_w ~ AF + FA +", CTRL, "|", FE0), d, "winsorizado 1/99 por produto")$r
# participação na variação identificadora do AF
info <- data.table(cnpj = r_af$cl, produto = d[obs(p0$m), produto], x2 = r_af$x^2)
top_org <- info[, .(s = sum(x2)), by = cnpj][order(-s)][1]
top_prod <- info[, .(s = sum(x2)), by = produto][order(-s)][1]
res$sem_top_org  <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d[cnpj != top_org$cnpj], "sem o órgão de maior participação")$r
res$sem_top_prod <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d[produto != top_prod$produto], "sem o produto de maior participação")$r
# mesma amostra: CNPJ × CNPJ+UASG
m_u <- est(paste("lnP100 ~ AF + FA +", CTRL, "| cnpj^uasg6^produto + produto^mes_abe"), d, "CNPJ×UASG×produto")
res$cnpj_uasg <- m_u$r
res$mesma_amostra_cnpj <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), d[obs(m_u$m)], "CNPJ×produto na amostra do CNPJ×UASG")$r
# lead: modo da próxima compra do mesmo órgão × produto em outro mês
setorder(d, cnpj, produto, d_abe)
cm <- unique(d[, .(cnpj, produto, numero_controle_pncp, mes_abe, AF)])
cm[, `:=`(AF_lead = shift(AF, -1), mes_lead = shift(mes_abe, -1)), by = .(cnpj, produto)]
cm <- cm[!is.na(AF_lead) & mes_lead > mes_abe, .(cnpj, produto, numero_controle_pncp, AF_lead)]
dl <- cm[d, on = .(cnpj, produto, numero_controle_pncp), nomatch = 0]
res$lead <- est(paste("lnP100 ~ AF + FA + AF_lead +", CTRL, "|", FE0), dl, "com modo da compra seguinte (lead)")$r
# todas as classes
da <- amostra_painel("todas", pr = pr)
salvar_json(attr(da, "funil"), E, "funil_todas_classes")
da[, ben := factor(beneficio)]
res$todas <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), da, "todas as classes")$r
rm(da); gc(FALSE)

# secundários: desconto, ln R e ln P na amostra do desconto
ds <- d[sigilo == 0 & !is.na(R)]
ds[, lnR100 := 100 * log(R)]
res$desconto <- est(paste("desconto ~ AF + FA +", CTRL, "|", FE0), ds, "desconto (p.p.)")$r
res$lnP_desc <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), ds, "ln P na amostra do desconto")$r
res$lnR_desc <- est(paste("lnR100 ~ AF + FA +", CTRL, "|", FE0), ds, "ln R na amostra do desconto")$r
ds[, desconto_w := { q <- quantile(desconto, c(.01, .99)); pmin(pmax(desconto, q[1]), q[2]) }]
res$desconto_w <- est(paste("desconto_w ~ AF + FA +", CTRL, "|", FE0), ds, "desconto winsorizado 1/99")$r

# complementar: ln(P/M), M = mediana produto×mês×UF de medianas por compra de OUTROS CNPJs
pc <- pr[modo %in% c("A", "AF", "FA") & !is.na(uf), .(pm = median(P)), by = .(produto, mes_abe, uf, cnpj, numero_controle_pncp)]
pc <- pc[produto %in% d$produto]
ref <- pc[, { m <- mediana_sem(pm, cnpj, min_itens = 5L, min_cnpj = 2L); .(cnpj = names(m), M = unname(m)) },
          by = .(produto, mes_abe, uf)]
dm <- ref[d, on = .(produto, mes_abe, uf, cnpj)][!is.na(M)]
dm[, lnPM := 100 * log(P / M)]
res$lnPM <- est(paste("lnPM ~ AF + FA +", CTRL, "|", FE0), dm, "ln(P/M) referência de outros CNPJs")$r
res$lnP_PM <- est(paste("lnP100 ~ AF + FA +", CTRL, "|", FE0), dm, "ln P na amostra de ln(P/M)")$r

tab <- rbindlist(res, fill = TRUE)
tab[, pct := pct(beta)]
salvar_csv(tab, E, "coeficientes")

# diagnósticos ------------------------------------------------------------------
dg <- list()
dg$itens <- nrow(d); dg$compras <- uniqueN(d$numero_controle_pncp); dg$cnpjs <- uniqueN(d$cnpj)
dg$produtos <- uniqueN(d$produto); dg$por_modo <- as.list(table(d$modo))
pares <- d[, .(nmodos = uniqueN(modo)), by = .(cnpj, produto)]
dg$pares_cnpj_produto <- nrow(pares); dg$pares_que_variam_modo <- pares[nmodos > 1, .N]
dg$g_efetivo_AF <- g_efetivo(r_af); dg$G_AF <- uniqueN(r_af$cl)
dg$orgao_maior_participacao <- list(cnpj = top_org$cnpj, participacao = top_org$s / sum(info$x2))
dg$produto_maior_participacao <- list(produto = top_prod$produto, participacao = top_prod$s / sum(info$x2))
part <- info[, .(s = sum(x2)), by = cnpj][order(-s)][, s := s / sum(s)]
dg$participacao_top10_orgaos <- sum(head(part$s, 10))
# pesos implícitos negativos: itens AF com tratamento residualizado negativo
xa <- data.table(AF = d[obs(p0$m), AF], x = r_af$x)
dg$parcela_itens_AF_peso_negativo <- xa[AF == 1, mean(x < 0)]
dg$soma_pesos_negativos_AF <- xa[AF == 1, sum(x[x < 0]) / sum(abs(x))]
salvar_json(dg, E, "diagnosticos")
salvar_csv(part[1:30], E, "participacao_orgaos_top30")
salvar_csv(d[, .(itens = .N, compras = uniqueN(numero_controle_pncp), cnpjs = uniqueN(cnpj),
                 lnP_media = mean(lnP)), by = .(modo, ano_abe, esfera_c)][order(modo, ano_abe)], E, "descritivas")
fechar_log()
