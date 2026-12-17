# =============================================================================
# C6_did_orgao_produto.R — DiD de Callaway e Sant'Anna (pacote did) no par
# órgão (CNPJ) × produto
#
# Painel par × trimestre de abertura (2022T4–2026T1), desfecho Y = média do
# índice e dos itens do par no trimestre (o índice já compara o mesmo produto no
# mesmo trimestre). Tratamento absorvente (intenção de tratar): o par entra no
# grupo g no primeiro trimestre em que compra em AF; reversões ao Aberto depois
# disso continuam "tratadas". Nunca tratados: pares que só compram em A.
# Inclusão: pares com ≥ 4 trimestres observados e o primeiro trimestre em A.
# Estimador: att_gt (regressão, controles "ainda não tratados"), painel não
# balanceado, EP agrupado no par e no CNPJ; agregações simples e dinâmica.
# Amostras: classes prioritárias (6505, 7510, 7530, 7930, 8540) e todas.
# Nota: notas_metodologicas/C6_did_orgao_produto.md
# =============================================================================
source("R/00_config.R"); source("R/00_inferencia.R"); source("R/00_amostras.R")
suppressPackageStartupMessages(library(did))
abrir_log("C6_did_orgao_produto")
E <- "C6_did_orgao_produto"
pr <- ler_trab("preco", c("modo", "cnpj", "produto", "classe", "trim_abe", "e", "d_abe"))
pr <- pr[modo %in% c("A", "AF") & !is.na(e) & d_abe <= as.IDate("2026-03-31")]
res <- list(); dyn <- list()
for (am in c("prioritarias", "todas")) {
  d <- if (am == "prioritarias") pr[classe %in% CLASSES_PRIORITARIAS] else pr
  pq <- d[, .(Y = mean(e), af = any(modo == "AF")), by = .(cnpj, produto, trim_abe)]
  pq[, par := paste(cnpj, produto)]
  setorder(pq, par, trim_abe)
  pq[, `:=`(nobs = .N, primeiro_af = af[1]), by = par]
  pq <- pq[nobs >= 4 & !primeiro_af]
  g <- pq[af == TRUE, .(G = min(trim_abe)), by = par]
  pq <- g[pq, on = "par"][is.na(G), G := 0L]
  t0 <- min(pq$trim_abe) - 1L
  pq[, `:=`(t = trim_abe - t0, G = fifelse(G > 0, G - t0, 0L), id = as.integer(factor(par)), cl = as.integer(factor(cnpj)))]
  msg(am, ": pares ", uniqueN(pq$id), "; tratados ", uniqueN(pq[G > 0, id]), "; linhas ", nrow(pq))
  salvar_csv(data.table(amostra = am, pares = uniqueN(pq$id), pares_tratados = uniqueN(pq[G > 0, id]),
                        cnpjs = uniqueN(pq$cnpj), cnpjs_tratados = uniqueN(pq[G > 0, cnpj]), linhas = nrow(pq)), E, paste0("painel_", am))
  o <- tryCatch(att_gt(yname = "Y", tname = "t", idname = "id", gname = "G", data = as.data.frame(pq),
                       control_group = "notyettreated", panel = TRUE, allow_unbalanced_panel = TRUE,
                       clustervars = c("id", "cl"), est_method = "reg", base_period = "universal", bstrap = TRUE, biters = 999),
                error = function(e) { msg("ERRO att_gt ", am, ": ", conditionMessage(e)); NULL })
  if (is.null(o)) next
  s <- aggte(o, type = "simple", na.rm = TRUE); dd <- aggte(o, type = "dynamic", na.rm = TRUE, min_e = -4, max_e = 4)
  res[[am]] <- data.table(amostra = am, att = s$overall.att, ep = s$overall.se, ic_inf = s$overall.att - 1.96 * s$overall.se,
                          ic_sup = s$overall.att + 1.96 * s$overall.se, pct = pct(s$overall.att))
  dyn[[am]] <- data.table(amostra = am, e = dd$egt, att = dd$att.egt, ep = dd$se.egt)
  capture.output(summary(o), file = file.path(dir_res(E), paste0("att_gt_", am, ".txt")))
}
salvar_csv(rbindlist(res, fill = TRUE), E, "att_simples")
salvar_csv(rbindlist(dyn, fill = TRUE), E, "att_dinamico")
fechar_log()
