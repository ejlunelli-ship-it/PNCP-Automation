# =============================================================================
# P9_fornecedores_redes.R — painel comprador–fornecedor–produto e indicadores de
# rede (pedido do usuário, 16/12/2026; Conley e Decarolis 2016).
#
# Fonte: licitantes_parser (todos os licitantes de cada item nos PDFs; X1),
# ligada ao item do PNCP pela chave do PDF (100% de correspondência), e os
# vencedores dos itens do Compras.gov.br (itens_base.cod_fornecedor).
#
# IMPORTANTE (viés pós-tratamento): o conjunto de participantes e a identidade
# do vencedor podem ser CONSEQUÊNCIAS do modo. As análises abaixo descrevem
# COMPOSIÇÃO e MECANISMOS e NÃO entram como controles na estimação do efeito
# total (C1). Indicadores de coordenação NÃO são prova de conluio.
#
#  A. Composição em torno das trocas de regime (mesmos eventos e controles do
#     C1, mesma inferência da 2ª versão — IF com tratadas e controles e
#     bootstrap conjunto):
#       - por compra: nº médio de licitantes por item (PDF); % de licitantes
#         incumbentes (já tinham dado lance na mesma UASG nos 365 dias
#         anteriores); % de vencedores incumbentes (já tinham vencido na UASG nos
#         365 dias anteriores; vencedores do Compras.gov.br);
#       - por janela: HHI das vitórias (itens homologados por fornecedor) — DiD
#         da variação pré → pós; e similaridade de Jaccard entre o conjunto de
#         licitantes da UASG antes e depois (tratada − média dos controles).
#  B. Indicadores de coordenação (amostra de 300 mil itens com 2 a 20
#     licitantes, metade Aberto e metade AF): para cada par de empresas com
#     ≥ 10 itens em comum, (i) "lift" de co-participação = itens em comum /
#     esperado sob independência dentro do mercado UF × classe de material;
#     (ii) vitórias do par no conjunto comum e alternância (rodízio). Sinal de
#     atenção: lift ≥ 5, ≥ 80% das vitórias com o par e cada empresa com ≥ 20%
#     das vitórias do par. Prevalência por modo e associação descritiva com o
#     índice de preço.
#  C. Incumbência: % de itens vencidos por incumbente na UASG por modo e ano e
#     associação dentro da UASG (MLP | UASG + mês).
# Nota: notas_metodologicas/P9_fornecedores_redes.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
abrir_log("P9_fornecedores_redes")
E <- "P9_fornecedores_redes"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); un <- b$un; cp <- b$cp; T <- b$T; M0 <- b$M0
AB <- pp$AB; evm <- pp$evm

# ---------------------------------------------------------------------------
# dados: licitantes ligados ao item, compra e UASG
# ---------------------------------------------------------------------------
pa <- ler_trab("parser", c("origem_banco", "uasg_pdf", "numero_compra_pdf", "item_pdf", "grupo_pdf", "numero_controle_pncp", "numero_item", "status_integracao", "modo_pdf"))[status_integracao == "associado"]
pa[, chave := paste(origem_banco, uasg_pdf, numero_compra_pdf, item_pdf, fcoalesce(as.character(grupo_pdf), ""), sep = "|")]
pa <- unique(pa[, .(chave, numero_controle_pncp, numero_item, modo_pdf)], by = "chave")
li <- ler_trab("licitantes", c("chave", "chave_documento", "vencedor", "desclassificado"))
li <- pa[li, on = "chave", nomatch = 0]; rm(pa); gc(FALSE)
co <- ler_trab("compras_base", c("numero_controle_pncp", "uasg6", "mes_abe", "d_abe", "modo", "uf", "fonte"))[fonte == "dados_abertos"]
li <- co[li, on = "numero_controle_pncp", nomatch = 0]
li[, fid := as.integer(factor(chave_documento))]
li[, chave_documento := NULL]; gc(FALSE)
msg("licitantes ligados a compras do Compras.gov.br: ", nrow(li), "; itens: ", uniqueN(li$chave), "; empresas: ", max(li$fid))
salvar_csv(li[, .(itens = uniqueN(chave), linhas = .N), by = .(modo, ano = mes_abe %/% 12L)][order(modo, ano)], E, "0_cobertura_licitantes")

# incumbência do licitante: lance na mesma UASG nos 365 dias anteriores
lb <- unique(li[, .(uasg6, fid, numero_controle_pncp, d_abe)])
setorder(lb, uasg6, fid, d_abe)
lb[, d_ant := shift(d_abe), by = .(uasg6, fid)]
lb[, inc_lic := !is.na(d_ant) & as.integer(d_abe - d_ant) <= 365 & as.integer(d_abe - d_ant) > 0]
li <- lb[, .(uasg6, fid, numero_controle_pncp, inc_lic)][li, on = .(uasg6, fid, numero_controle_pncp)]
rm(lb); gc(FALSE)
# vencedores (Compras.gov.br, todos os itens homologados)
iv <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "uasg6", "modo", "mes_abe", "d_res", "homol", "cod_fornecedor", "codigo_classe", "uf"))[homol == TRUE & !is.na(cod_fornecedor) & cod_fornecedor != "" & !is.na(d_res)]
setorder(iv, uasg6, cod_fornecedor, d_res)
iv[, d_ant := shift(d_res), by = .(uasg6, cod_fornecedor)]
iv[, inc_venc := !is.na(d_ant) & as.integer(d_res - d_ant) <= 365 & as.integer(d_res - d_ant) > 0]

# ---------------------------------------------------------------------------
# A. composição em torno das trocas
# ---------------------------------------------------------------------------
cpc <- li[, .(n_lic_item = .N / uniqueN(numero_item), pct_lic_incumbente = 100 * mean(inc_lic)), by = numero_controle_pncp]
cpv <- iv[, .(pct_venc_incumbente = 100 * mean(inc_venc)), by = numero_controle_pncp]
cp2 <- cpv[cpc[cp[, .(numero_controle_pncp, ui, ti)], on = "numero_controle_pncp"], on = "numero_controle_pncp"]
cp2[, ln_lic_item := log(n_lic_item)]
cp2 <- cp2[!is.na(ti) & ti >= 1 & ti <= b$T_out]
Oe <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "e", un$ui, T)
compA <- rbindlist(lapply(c("ln_lic_item", "pct_lic_incumbente", "pct_venc_incumbente"), function(y) {
  Oy <- matrizes_desfecho(cp2, y, un$ui, T)
  x <- contrastes(evm, Oy, b, ab = AB, O_am = Oe, rotulo = y)
  if (is.null(x)) return(NULL)
  bc <- boot_conjunto(list(x), B = 1999L)
  cbind(data.table(desfecho = y, eventos = nrow(x$r)), variancia_if(x)[, .(tau, ep_if, p_if, ic_if_inf, ic_if_sup)],
        resumo_boot(tau_de(x), bc[, 1])[, .(ep_boot_conj, ic_perc_inf, ic_perc_sup, p_boot_conj)])
}))
# janela: HHI das vitórias (DiD com sinal) e Jaccard dos licitantes (nível, tratada − controles)
x0 <- contrastes(evm, Oe, b, ab = AB)
iv[, ui := un$ui[match(uasg6, un$uasg6)]][, ti := mes_abe - M0 + 1L]
setkey(iv, ui, ti)
lu <- unique(li[, .(ui = un$ui[match(uasg6, un$uasg6)], ti = mes_abe - M0 + 1L, fid)])[!is.na(ui)]
setkey(lu, ui, ti)
hhi <- function(u, a, z) { v <- iv[J(u, a:z), nomatch = 0, cod_fornecedor]; if (length(v) < 3) return(NA_real_); s <- table(v) / length(v); 10000 * sum(s^2) }
jac <- function(u, t) { A <- lu[J(u, (t - 6):(t - 1)), nomatch = 0, unique(fid)]; B <- lu[J(u, t:(t + 5)), nomatch = 0, unique(fid)]
  if (length(A) < 3 || length(B) < 3) return(NA_real_); length(intersect(A, B)) / length(union(A, B)) }
custom <- function(f_unid, com_sinal, rot) {
  r <- copy(x0$r); cl <- copy(x0$cl)
  r[, vt := mapply(function(u, t) f_unid(u, t), ui, ti)]
  cl[, vc := mapply(function(u, t) f_unid(u, t), uc, r$ti[i])]
  cl <- cl[is.finite(vc)]
  okc <- cl[, .N, by = i][N >= 5, i]
  r <- r[is.finite(vt) & i %in% okc]; cl <- cl[i %in% r$i]
  mp <- setNames(seq_len(nrow(r)), r$i); cl[, i := mp[as.character(i)]]; r[, i := .I]
  r[, `:=`(delta_tratada = vt, delta_controles = cl[, mean(vc), by = i][order(i)]$V1)]
  r[, did := delta_tratada - delta_controles]
  if (!com_sinal) r[, s := 1L]
  cl[, dc := vc]
  x <- list(r = r, cl = cl, rotulo = rot)
  bc <- boot_conjunto(list(x), B = 1999L)
  cbind(data.table(desfecho = rot, eventos = nrow(r)), variancia_if(x)[, .(tau, ep_if, p_if, ic_if_inf, ic_if_sup)],
        resumo_boot(tau_de(x), bc[, 1])[, .(ep_boot_conj, ic_perc_inf, ic_perc_sup, p_boot_conj)])
}
compA <- rbind(compA,
  custom(function(u, t) hhi(u, t, t + 5) - hhi(u, t - 6, t - 1), TRUE, "Δ HHI das vitórias (pós − pré; DiD com sinal = efeito do AF)"),
  custom(jac, FALSE, "Jaccard dos licitantes pré × pós (tratada − controles, sem sinal)"), fill = TRUE)
salvar_csv(compA, E, "A_composicao_em_torno_das_trocas")

# ---------------------------------------------------------------------------
# B. indicadores de coordenação (amostra)
# ---------------------------------------------------------------------------
itm <- li[, .(n = .N, modo = modo[1]), by = chave][n >= 2 & n <= 20 & modo %in% c("A", "AF")]
set.seed(SEMENTE)
am <- itm[, .SD[sample.int(.N, min(.N, 150000L))], by = modo]$chave
cls <- unique(iv[, .(numero_controle_pncp, numero_item, codigo_classe)])
la <- li[chave %in% am, .(chave, fid, venc = fcoalesce(vencedor, 0L), numero_controle_pncp, numero_item, uf, modo)]
la <- cls[la, on = .(numero_controle_pncp, numero_item)]
la[, mercado := paste(uf, fcoalesce(as.character(codigo_classe), "?"))]
pares <- la[, { f <- sort(unique(fid)); if (length(f) < 2) NULL else { cmb <- t(combn(f, 2)); .(a = cmb[, 1], b2 = cmb[, 2]) } },
            by = .(chave, mercado, modo)]
msg("pares × item na amostra: ", nrow(pares))
vit <- la[venc == 1L, .(chave, fid_venc = fid)]
vit <- unique(vit, by = "chave")
pares <- vit[pares, on = "chave"]
pm <- pares[, .(comum = .N, venc_a = sum(fid_venc == a, na.rm = TRUE), venc_b = sum(fid_venc == b2, na.rm = TRUE),
                pct_af = mean(modo == "AF")), by = .(a, b2)][comum >= 10]
# esperado sob independência no mercado
nfm <- unique(la[, .(chave, mercado, fid)])[, .(n_f = .N), by = .(mercado, fid)]
nm <- unique(la[, .(chave, mercado)])[, .(N_m = .N), by = mercado]
pmk <- pares[pm[, .(a, b2)], on = .(a, b2), nomatch = 0][, .(j = .N), by = .(a, b2, mercado)]
# (junções explícitas: em x[i, on = .(fid = a)] o data.table devolve a coluna com o nome de x, e 'a' se perdia)
pmk <- merge(pmk, setnames(copy(nfm), c("fid", "n_f"), c("a", "n_a")), by = c("mercado", "a"), all.x = TRUE)
pmk <- merge(pmk, setnames(copy(nfm), c("fid", "n_f"), c("b2", "n_b")), by = c("mercado", "b2"), all.x = TRUE)
pmk <- merge(pmk, nm, by = "mercado", all.x = TRUE)
esp <- pmk[, .(esperado = sum(n_a * n_b / N_m)), by = .(a, b2)]
pm <- esp[pm, on = .(a, b2)]
pm[, `:=`(lift = comum / esperado, pct_vitorias_par = (venc_a + venc_b) / comum,
          alternancia = fifelse(venc_a + venc_b > 0, pmin(venc_a, venc_b) / (venc_a + venc_b), NA_real_))]
pm[, sinal_atencao := lift >= 5 & pct_vitorias_par >= .8 & alternancia >= .2]
salvar_csv(pm[, .(pares = .N, com_sinal = sum(sinal_atencao, na.rm = TRUE), lift_mediano = median(lift, na.rm = TRUE),
                  lift_p90 = quantile(lift, .9, na.rm = TRUE))], E, "B_pares_resumo")
salvar_csv(pm[sinal_atencao == TRUE][order(-lift)][, .(par = .I, comum, esperado, lift, venc_a, venc_b, pct_vitorias_par, alternancia, pct_af)],
           E, "B_pares_com_sinal_anonimizados")
flag <- pm[sinal_atencao == TRUE, .(a, b2)]
it_flag <- unique(pares[flag, on = .(a, b2), nomatch = 0, .(chave)])[, com_par_sinal := 1L]
itf <- it_flag[itm[chave %in% am], on = "chave"][, com_par_sinal := fcoalesce(com_par_sinal, 0L)]
salvar_csv(itf[, .(itens = .N, pct_com_par_sinal = 100 * mean(com_par_sinal)), by = modo], E, "B_prevalencia_por_modo")
# associação descritiva com o índice de preço
pa2 <- ler_trab("parser", c("origem_banco", "uasg_pdf", "numero_compra_pdf", "item_pdf", "grupo_pdf", "numero_controle_pncp", "numero_item", "status_integracao"))[status_integracao == "associado"]
pa2[, chave := paste(origem_banco, uasg_pdf, numero_compra_pdf, item_pdf, fcoalesce(as.character(grupo_pdf), ""), sep = "|")]
itf <- unique(pa2[, .(chave, numero_controle_pncp, numero_item)], by = "chave")[itf, on = "chave"]
pr <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "e", "uasg6", "cnpj", "produto", "trim_abe"))[!is.na(e)]
itf <- pr[itf, on = .(numero_controle_pncp, numero_item), nomatch = 0]
if (nrow(itf) > 1000) salvar_csv(rbind(
  coef_tab(feols(e ~ com_par_sinal | produto^trim_abe, itf, cluster = ~cnpj, notes = FALSE, warn = FALSE), "com_par_sinal", "e ~ par com sinal | produto×trimestre"),
  coef_tab(feols(e ~ com_par_sinal | uasg6 + produto^trim_abe, itf, cluster = ~cnpj, notes = FALSE, warn = FALSE), "com_par_sinal", "e ~ par com sinal | UASG + produto×trimestre")),
  E, "B_associacao_preco_descritiva")

# ---------------------------------------------------------------------------
# C. incumbência
# ---------------------------------------------------------------------------
ivm <- iv[modo %in% c("A", "AF", "FA")]
salvar_csv(ivm[, .(itens = .N, pct_vencedor_incumbente = 100 * mean(inc_venc)), by = .(modo, ano = mes_abe %/% 12L)][order(modo, ano)], E, "C_incumbencia_por_modo_ano")
ivm[, `:=`(AF = as.integer(modo == "AF"), FA = as.integer(modo == "FA"), y = 100 * inc_venc, cnpj = un$cnpj[ui])]
salvar_csv(rbind(coef_tab(feols(y ~ AF + FA | mes_abe, ivm, cluster = ~uasg6, notes = FALSE, warn = FALSE), c("AF", "FA"), "vencedor incumbente ~ modo | mês"),
                 coef_tab(feols(y ~ AF + FA | uasg6 + mes_abe, ivm, cluster = ~uasg6, notes = FALSE, warn = FALSE), c("AF", "FA"), "vencedor incumbente ~ modo | UASG + mês")),
           E, "C_incumbencia_associacao")
salvar_csv(compA, E, "A_composicao_em_torno_das_trocas")
fechar_log()
