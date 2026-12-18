# =============================================================================
# 09_mecanismos.R — M8: mecanismos como DESFECHOS separados (nunca controles).
#  1. Composição de participantes em torno das trocas (código do P9 da V2, mesmos
#     eventos/controles do C1), com Holm nos 5 desfechos, por sentido, e a
#     relevância econômica do Jaccard (escala dos controles).
#  2. D3: verificação da convenção de sinais nos arquivos da V1 e leitura
#     proporcional (dlog) × em p.p. do estimado (ganho).
#  3. Distinções de leitura (lances × preço homologado × efeito do regime ×
#     despesa); a economia em R$ do D3 NÃO é efeito causal do AF.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_motor_eventos.R"); source("R/00_c1_dependencia.R")
source("R/00_indices.R")
abrir_log("09_mecanismos")
E <- "09_mecanismos"
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal"); un <- b$un; cp <- b$cp; T <- b$T; M0 <- b$M0
AB <- pp$AB; evm <- pp$evm
xc <- readRDS(file.path(DIR_TRAB, "x_c1.rds")); x0 <- xc$x0

# dados (idêntico ao P9 da V2) ----------------------------------------------------------
pa <- ler_trab("parser", c("origem_banco", "uasg_pdf", "numero_compra_pdf", "item_pdf", "grupo_pdf", "numero_controle_pncp", "numero_item", "status_integracao", "modo_pdf"))[status_integracao == "associado"]
pa[, chave := paste(origem_banco, uasg_pdf, numero_compra_pdf, item_pdf, fcoalesce(as.character(grupo_pdf), ""), sep = "|")]
pa <- unique(pa[, .(chave, numero_controle_pncp, numero_item, modo_pdf)], by = "chave")
li <- ler_trab("licitantes", c("chave", "chave_documento", "vencedor", "desclassificado"))
li <- pa[li, on = "chave", nomatch = 0]; rm(pa); gc(FALSE)
co <- ler_trab("compras_base", c("numero_controle_pncp", "uasg6", "mes_abe", "d_abe", "modo", "uf", "fonte"))[fonte == "dados_abertos"]
li <- co[li, on = "numero_controle_pncp", nomatch = 0]; rm(co); gc(FALSE)
li[, fid := as.integer(factor(chave_documento))]; li[, chave_documento := NULL]; gc(FALSE)
lb <- unique(li[, .(uasg6, fid, numero_controle_pncp, d_abe)])
setorder(lb, uasg6, fid, d_abe)
lb[, d_ant := shift(d_abe), by = .(uasg6, fid)]
lb[, inc_lic := !is.na(d_ant) & as.integer(d_abe - d_ant) <= 365 & as.integer(d_abe - d_ant) > 0]
li <- lb[, .(uasg6, fid, numero_controle_pncp, inc_lic)][li, on = .(uasg6, fid, numero_controle_pncp)]
rm(lb); gc(FALSE)
iv <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item", "uasg6", "modo", "mes_abe", "d_res", "homol", "cod_fornecedor"))[homol == TRUE & !is.na(cod_fornecedor) & cod_fornecedor != "" & !is.na(d_res)]
setorder(iv, uasg6, cod_fornecedor, d_res)
iv[, d_ant := shift(d_res), by = .(uasg6, cod_fornecedor)]
iv[, inc_venc := !is.na(d_ant) & as.integer(d_res - d_ant) <= 365 & as.integer(d_res - d_ant) > 0]

# 1. composição em torno das trocas ---------------------------------------------------------
cpc <- li[, .(n_lic_item = .N / uniqueN(numero_item), pct_lic_incumbente = 100 * mean(inc_lic)), by = numero_controle_pncp]
cpv <- iv[, .(pct_venc_incumbente = 100 * mean(inc_venc)), by = numero_controle_pncp]
cp2 <- cpv[cpc[cp[, .(numero_controle_pncp, ui, ti)], on = "numero_controle_pncp"], on = "numero_controle_pncp"]
cp2[, ln_lic_item := 100 * log(n_lic_item)]          # em log-pontos (a V2 reportava em ln)
cp2 <- cp2[!is.na(ti) & ti >= 1 & ti <= b$T_out]
Oe <- matrizes_desfecho(cp[!is.na(ti) & ti >= 1 & ti <= T], "e", un$ui, T)
sub_x <- function(x, keep) { r <- x$r[keep]; mp <- setNames(seq_len(nrow(r)), r$i); cl <- x$cl[i %in% r$i][, i := mp[as.character(i)]]
  r[, i := .I]; list(r = r, cl = cl, rotulo = x$rotulo) }
lin <- list()
for (y in c("ln_lic_item", "pct_lic_incumbente", "pct_venc_incumbente")) {
  Oy <- matrizes_desfecho(cp2, y, un$ui, T)
  x <- contrastes(evm, Oy, b, ab = AB, O_am = Oe, rotulo = y)
  lin[[length(lin) + 1]] <- resumo_x(x, AB, y, B = 4999L)[, `:=`(desfecho = y, sentido = "todos (efeito do AF)")]
  for (sg in c(1L, -1L)) lin[[length(lin) + 1]] <- resumo_x(sub_x(x, x$r$s == sg), AB, y, B = 4999L)[, `:=`(desfecho = y, sentido = if (sg == 1L) "A→AF" else "AF→A (efeito do AF)")]
}
iv[, ui := un$ui[match(uasg6, un$uasg6)]][, ti := mes_abe - M0 + 1L]
setkey(iv, ui, ti)
lu <- unique(li[, .(ui = un$ui[match(uasg6, un$uasg6)], ti = mes_abe - M0 + 1L, fid)])[!is.na(ui)]
setkey(lu, ui, ti)
hhi <- function(u, a, z) { v <- iv[J(u, a:z), nomatch = 0, cod_fornecedor]; if (length(v) < 3) return(NA_real_); s <- table(v) / length(v); 10000 * sum(s^2) }
jac <- function(u, t) { A <- lu[J(u, (t - 6):(t - 1)), nomatch = 0, unique(fid)]; B <- lu[J(u, t:(t + 5)), nomatch = 0, unique(fid)]
  if (length(A) < 3 || length(B) < 3) return(NA_real_); length(intersect(A, B)) / length(union(A, B)) }
custom_x <- function(f_unid, com_sinal, rot) {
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
  list(r = r, cl = cl, rotulo = rot)
}
xh <- custom_x(function(u, t) hhi(u, t, t + 5) - hhi(u, t - 6, t - 1), TRUE, "Δ HHI das vitórias")
xj <- custom_x(jac, FALSE, "Jaccard dos licitantes pré × pós (tratada − controles; sem sinal)")
lin[[length(lin) + 1]] <- resumo_x(xh, AB, xh$rotulo, B = 4999L)[, `:=`(desfecho = "hhi", sentido = "todos (efeito do AF)")]
lin[[length(lin) + 1]] <- resumo_x(xj, AB, xj$rotulo, B = 4999L)[, `:=`(desfecho = "jaccard", sentido = "trocas (sem sinal)")]
for (sg in c(1L, -1L)) { z <- x0$r$s[match(xj$r$k, x0$r$k)]
  lin[[length(lin) + 1]] <- resumo_x(sub_x(xj, z == sg), AB, xj$rotulo, B = 4999L)[, `:=`(desfecho = "jaccard", sentido = if (sg == 1L) "A→AF" else "AF→A") ] }
comp <- rbindlist(lin, fill = TRUE)
prin <- comp$sentido %in% c("todos (efeito do AF)", "trocas (sem sinal)")
comp[prin, `:=`(p_if_holm5 = holm(p_if), p_boot_holm5 = holm(p_boot))]
salvar_csv(comp, E, "1_composicao_desfechos")
# relevância do Jaccard: escala dos controles
jc <- xj$cl[, .(jaccard_controle = vc)]
salvar_json(list(tau_jaccard = tau_de(xj), jaccard_medio_controles = mean(jc$jaccard_controle), dp_jaccard_controles = sd(jc$jaccard_controle),
                 jaccard_medio_tratadas = mean(xj$r$delta_tratada), tau_em_dp_dos_controles = tau_de(xj) / sd(jc$jaccard_controle),
                 tau_relativo_a_media = tau_de(xj) / mean(jc$jaccard_controle),
                 leitura = "Jaccard é o nível de sobreposição pré × pós; o contraste é tratada − controles SEM sinal (mede a troca em qualquer sentido, não o AF). Não é ajustado como controle de nada."),
          E, "1_jaccard_relevancia")
rm(li, iv, lu); gc(FALSE)

# 2. D3: convenção de sinais ---------------------------------------------------------------------
d3 <- fread(file.path(RAIZ_V1, "resultados", "D3_etapas_pdf", "regressao_primeira_diferenca_AF_todos.csv"))
md <- fread(file.path(RAIZ_V1, "resultados", "D3_etapas_pdf", "medias_AF_todos.csv"))
he <- fread(file.path(RAIZ_V1, "resultados", "D3_etapas_pdf", "heterogeneidade_AF_todos.csv"))[variavel == "faixa_lic"]
dlog <- md[variavel == "dlog", media]; ganho <- md[variavel == "ganho", media]
stopifnot(dlog < 0, ganho > 0)    # convenção: Δ = 100[ln(após) − ln(aberta)] < 0 quando a fechada reduz
r2 <- d3[modelo == "R2" & termo %in% c("ln_lic_c", "sig_c")]
r2[, leitura := fcase(termo == "ln_lic_c" & beta < 0, "mais licitantes ↔ queda PROPORCIONAL maior na etapa fechada (associação)",
                      termo == "ln_lic_c" & beta > 0, "mais licitantes ↔ queda proporcional menor",
                      termo == "sig_c" & beta > 0, "orçamento sigiloso ↔ queda proporcional MENOR (associação)",
                      termo == "sig_c" & beta < 0, "orçamento sigiloso ↔ queda proporcional maior")]
salvar_csv(r2, E, "2_D3_sinais_verificados")
he[, ordem := as.numeric(sub("^\\((\\d+),.*", "\\1", grupo))]
salvar_csv(he[order(ordem), .(faixa_licitantes = grupo, itens, desconto_etapa_aberta_pp = d1, ganho_etapa_fechada_pp = ganho)], E, "2_D3_ganho_por_faixa_de_licitantes")
salvar_json(list(media_dlog = dlog, media_ganho_pp = ganho,
  nota = paste("dlog mede a queda proporcional em relação ao melhor lance da aberta; ganho mede a queda em p.p. do ESTIMADO.",
               "Com mais licitantes o lance da aberta já é mais baixo, então as duas escalas podem divergir: em p.p. do estimado, o ganho da fechada",
               "é maior nas faixas intermediárias e menor acima de 20 licitantes (2_D3_ganho_por_faixa_de_licitantes.csv). Ambas são associações.")),
  E, "2_D3_leitura")

# 3. distinções de leitura -------------------------------------------------------------------
eco <- fread(file.path(RAIZ_V1, "resultados", "D3_etapas_pdf", "economia_AF_todos.csv"))
salvar_json(list(
  i_reducao_mecanica = "redução do melhor lance entre a etapa aberta e a fechada DENTRO do AF (D3): descreve a dinâmica do leilão; não há contrafactual (o mesmo item em A).",
  ii_preco_relativo = "preço homologado relativo à referência (índice e): A2/A5 são associações entre unidades; P4 mostra que não dependem da definição de produto.",
  iii_efeito_do_regime = "C1: efeito da troca de regime na mesma UASG, sob tendências paralelas; faixa compatível em resultados/06–08.",
  iv_despesa_efetiva = "não identificada: sem contratos, aditivos ou execução (Decarolis 2014); itens fracassados sem preço; nenhuma economia fiscal causal é calculada.",
  economia_D3_v1 = eco[, .(ano, versao, economia_segunda_etapa)],
  aviso = "Os ~R$ 11 bilhões/ano do D3 (V1) são a soma da redução mecânica entre etapas do AF (valor da aberta − após a fechada), não economia causal do AF frente ao Aberto."),
  E, "3_distincoes_de_leitura")
fechar_log()
