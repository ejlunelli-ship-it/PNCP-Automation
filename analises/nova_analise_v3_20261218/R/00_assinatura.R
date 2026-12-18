# =============================================================================
# 00_assinatura.R — itens da cesta com a descrição detalhada do PDF e a
# assinatura técnica, recalculados com o código LITERAL do P4 da V2 (seções 1–3)
# e a semente da V2 (o Jaccard sorteia descrições). Grava trabalho/p4_itens.fst e
# trabalho/p4_familias.fst. Não lê preço até a junção final (igual à V2).
# =============================================================================
itens_cesta_assinatura <- function() {
  ck <- ler_rds("cesta"); cesta <- ck$cesta
  it <- ler_trab("itens_base", c("id", "numero_controle_pncp", "numero_item", "produto", "material"))[material == TRUE & !is.na(produto)]
  ds <- ler_itens(c("id", "descricao_resumida"), desc = TRUE)
  it <- ds[it, on = "id"]; rm(ds); gc(FALSE)
  it <- it[produto %in% cesta$familia]
  norm_txt <- function(x) { x <- toupper(iconv(x, "UTF-8", "ASCII//TRANSLIT")); x <- gsub("[^A-Z0-9,.%/ ]", " ", x); gsub("\\s+", " ", trimws(x)) }
  pa <- ler_trab("parser", c("parser_rowid", "numero_controle_pncp", "numero_item", "status_integracao"))[status_integracao == "associado"]
  dp <- ler_trab("descricoes_pdf")
  pa <- dp[pa, on = "parser_rowid"][!is.na(descricao_item) & nchar(descricao_item) >= 5]
  pa <- unique(pa, by = c("numero_controle_pncp", "numero_item"))
  rm(dp); gc(FALSE)
  it <- pa[, .(numero_controle_pncp, numero_item, desc_pdf = descricao_item)][it, on = .(numero_controle_pncp, numero_item)]
  rm(pa); gc(FALSE)
  UNID <- "(MG|MCG|G|KG|ML|L|LT|LITROS?|CM|MM|M|M2|M3|UI|%|W|V|MAH|GB|TB|POL|FOLHAS?|FLS|UN|UNID|UNIDADES?|CAPS|COMP)"
  assin <- function(x) {
    x <- norm_txt(x)
    m <- regmatches(x, gregexpr(paste0("[0-9]+([.,][0-9]+)?\\s?", UNID, "\\b"), x))
    vapply(m, function(v) if (!length(v)) "" else paste(sort(unique(gsub("\\s", "", gsub(",", ".", v)))), collapse = ";"), "")
  }
  tok <- function(x) lapply(strsplit(norm_txt(x), " "), function(v) unique(v[nchar(v) >= 2]))
  itd <- it[!is.na(desc_pdf)]
  itd[, assinatura := assin(desc_pdf)]
  set.seed(SEMENTE_V2)
  fam <- itd[, {
    tab <- sort(table(assinatura), decreasing = TRUE)
    tk <- tok(if (.N > 60) desc_pdf[sample.int(.N, 60)] else desc_pdf)
    np <- length(tk)
    jac <- if (np >= 2) { pr <- t(combn(np, 2)); if (nrow(pr) > 200) pr <- pr[sample.int(nrow(pr), 200), , drop = FALSE]
      mean(apply(pr, 1, function(ij) { a <- tk[[ij[1]]]; b <- tk[[ij[2]]]; if (!length(union(a, b))) NA_real_ else length(intersect(a, b)) / length(union(a, b)) }), na.rm = TRUE) } else NA_real_
    .(itens_descritos = .N, assinatura_modal = names(tab)[1], parcela_modal = as.numeric(tab[1]) / .N,
      assinaturas = length(tab), jaccard_medio = jac)
  }, by = produto][itens_descritos >= 10]
  fam <- cesta[fam, on = c(familia = "produto")]
  regra <- function(pm, jm) fam$parcela_modal >= pm & fam$jaccard_medio >= jm
  fam[, `:=`(homog_base = regra(.8, .5), homog_branda = regra(.6, .4), homog_rigorosa = regra(.9, .6))]
  salvar_trab(fam, "p4_familias")
  pr <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "produto", "uasg6", "cnpj", "modo", "lnP", "lnq", "trim_abe", "mes_abe",
                            "e", "esfera_c", "uf", "sigilo", "srp", "classe", "ano_abe", "quantidade"))[modo %in% c("A", "AF") & produto %in% cesta$familia]
  cob <- itd[, .(numero_controle_pncp, numero_item, assinatura)][pr, on = .(numero_controle_pncp, numero_item)]
  d <- cob[, `:=`(AF = as.integer(modo == "AF"), y = 100 * lnP, prod_sig = paste(produto, assinatura, sep = "#"))]
  d <- fam[, .(familia, homog_base, homog_rigorosa)][d, on = c(familia = "produto")]
  salvar_trab(d, "p4_itens")
  d
}
