# =============================================================================
# 00_amostras.R — amostras compartilhadas pelos módulos associativos A1, A2 e A3
#
# amostra_painel(classes, modos, fim): itens da base de preço (trabalho/preco.fst)
#  - abertura de 2022-11-01 até `fim` (padrão 2026-04-30: depois de 17/04/2026 a
#    fonte deixou de informar o CATMAT; ver 01_dados_e_definicoes.md);
#  - resultado entre a abertura e a data do snapshot (11/12/2026);
#  - quantidade prevista > 0, SRP conhecido;
#  - CATMAT com classe e PDM únicos na base (identidade consistente);
#  - classes: "prioritarias" (6505 medicamentos, 7510 escritório, 7530 papel,
#    7930 limpeza, 8540 papéis sanitários) ou "todas";
#  - recorrência: produto em ≥ 5 compras, ≥ 3 CNPJs e ≥ 3 meses; par CNPJ ×
#    produto em ≥ 2 compras e ≥ 2 meses (aplicada depois de restringir aos modos).
# =============================================================================
CLASSES_PRIORITARIAS <- c(6505L, 7510L, 7530L, 7930L, 8540L)
SNAPSHOT <- as.IDate("2026-12-11")

amostra_painel <- function(classes = c("prioritarias", "todas"), modos = c("A", "AF", "FA"),
                           fim = as.IDate("2026-04-30"), pr = NULL) {
  classes <- match.arg(classes)
  if (is.null(pr)) pr <- ler_trab("preco")
  funil <- list(base_preco = nrow(pr))
  d <- pr[modo %in% modos & d_abe >= as.IDate("2022-11-01") & d_abe <= fim]
  funil$modos_periodo <- nrow(d)
  d <- d[!is.na(d_res) & d_res >= d_abe & d_res <= SNAPSHOT & quantidade > 0 & !is.na(srp)]
  funil$resultado_quantidade_srp <- nrow(d)
  ident <- merge(unique(pr[!is.na(catmat), .(catmat, classe)])[, .(n_classe = .N), by = catmat],
                 unique(pr[!is.na(catmat), .(catmat, codigo_pdm)])[, .(n_pdm = .N), by = catmat], by = "catmat")
  d <- d[catmat %in% ident[n_classe == 1 & n_pdm == 1, catmat] & !is.na(classe) & classe > 0 & codigo_pdm > 0]
  funil$identidade_consistente <- nrow(d)
  if (classes == "prioritarias") d <- d[classe %in% CLASSES_PRIORITARIAS]
  funil$classes <- nrow(d)
  # contagem de distintos por grupo via unique() + .N (uniqueN agrupado é lento em milhões de linhas)
  conta <- function(d, g, v) unique(d[, c(g, v), with = FALSE])[, .N, by = g]
  repeat {   # recorrência (iterada até estabilizar)
    n0 <- nrow(d)
    p1 <- Reduce(function(a, b) merge(a, b, by = "produto"),
                 list(setnames(conta(d, "produto", "numero_controle_pncp"), "N", "nc"),
                      setnames(conta(d, "produto", "cnpj"), "N", "no"),
                      setnames(conta(d, "produto", "mes_abe"), "N", "nm")))
    d <- d[produto %in% p1[nc >= 5 & no >= 3 & nm >= 3, produto]]
    p2 <- merge(setnames(conta(d, c("cnpj", "produto"), "numero_controle_pncp"), "N", "nc"),
                setnames(conta(d, c("cnpj", "produto"), "mes_abe"), "N", "nm"), by = c("cnpj", "produto"))
    d <- d[p2[nc >= 2 & nm >= 2, .(cnpj, produto)], on = .(cnpj, produto), nomatch = 0]
    if (nrow(d) == n0) break
  }
  funil$recorrencia <- nrow(d)
  d[, modo := factor(modo, levels = intersect(c("A", "AF", "FA"), modos))]
  d[, `:=`(AF = as.integer(modo == "AF"), FA = as.integer(modo == "FA"))]
  d[, lnP100 := 100 * lnP]
  attr(d, "funil") <- funil
  d[]
}
