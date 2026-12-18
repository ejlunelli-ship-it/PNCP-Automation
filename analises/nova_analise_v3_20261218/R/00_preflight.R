# =============================================================================
# 00_preflight.R — verificação do ambiente e dos insumos antes da 3ª versão.
# Confere arquivos, pacotes, permissões, esquema do banco (só leitura), chaves,
# unidades e leitura em amostras pequenas. Não estima nada.
# Saídas: resultados/00_preflight/*.csv|json, sessionInfo.txt
# Falha crítica (insumo essencial ausente) → código de saída 2.
# =============================================================================
setwd("D:/nova analise terceira versao")
source("R/00_config.R")
abrir_log("00_preflight")
E <- "00_preflight"
criticos <- character()

# 1. pacotes ----------------------------------------------------------------
pk <- c("data.table", "fixest", "fst", "DBI", "RSQLite", "jsonlite", "HonestDiD", "did", "quadprog", "ggplot2", "digest", "sandwich")
pkt <- data.table(pacote = pk, instalado = vapply(pk, requireNamespace, TRUE, quietly = TRUE))
pkt[, versao := vapply(pacote, function(p) if (requireNamespace(p, quietly = TRUE)) as.character(packageVersion(p)) else NA_character_, "")]
salvar_csv(pkt, E, "pacotes")
if (!all(pkt$instalado[pkt$pacote %in% c("data.table", "fixest", "fst", "DBI", "RSQLite", "HonestDiD", "ggplot2", "digest")]))
  criticos <- c(criticos, "pacote essencial ausente")
writeLines(capture.output(sessionInfo()), file.path(RAIZ, "sessionInfo.txt"))

# 2. arquivos de trabalho e resultados V1/V2 ----------------------------------
ess <- c("c1_base.rds", "c1_principal.rds", "c1_itens.rds", "preco.fst", "itens_base.fst", "compras_base.fst", "cesta.rds",
         "parser_base.fst", "licitantes.fst", "lances_item_etapa.fst", "descricoes_pdf.fst", "p1_contrastes.rds")
arq <- rbindlist(lapply(ess, function(a) { f <- caminho_trab(a); fi <- file.info(f)
  data.table(arquivo = a, caminho = f, existe = file.exists(f), bytes = fi$size, mtime = format(fi$mtime), legivel = file.access(f, 4) == 0) }))
salvar_csv(arq, E, "arquivos_trabalho")
if (any(!arq$existe)) criticos <- c(criticos, paste("falta", arq[existe == FALSE, arquivo]))
res_v2 <- data.table(arquivo = list.files(DIR_RES_V2, recursive = TRUE))
res_v2[, bytes := file.size(file.path(DIR_RES_V2, arquivo))]
salvar_csv(res_v2, E, "inventario_resultados_v2")
# permissões: V1/V2 só leitura por convenção (não gravamos); V3 gravável
perm <- data.table(pasta = c(RAIZ, RAIZ_V2, RAIZ_V1), gravavel = file.access(c(RAIZ, RAIZ_V2, RAIZ_V1), 2) == 0,
                   uso_na_v3 = c("escrita", "só leitura", "só leitura"))
salvar_csv(perm, E, "permissoes")

# 3. impressões digitais (SHA-256 dos insumos de tamanho viável; banco: tamanho e mtime) ----
sha <- rbindlist(lapply(arq[existe == TRUE, caminho], function(f) {
  t0 <- Sys.time(); h <- if (file.size(f) < 3e9) digest::digest(file = f, algo = "sha256") else NA_character_
  data.table(caminho = f, bytes = file.size(f), sha256 = h, seg = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)) }))
salvar_csv(sha, E, "sha256_insumos")
antes <- impressao_banco()
v1 <- jsonlite::fromJSON(file.path(DIR_TRAB_V1, "extracao_meta.json"))
banco <- list(atual = antes, registrado_v1 = v1$banco_antes,
              igual_v1 = identical(antes$bytes, v1$banco_antes$bytes) && identical(antes$mtime, v1$banco_antes$mtime),
              sha256 = "não calculado: 123 GB em HD externo (horas de leitura); identidade por tamanho + mtime, como V1/V2")
if (!banco$igual_v1) criticos <- c(criticos, "banco diferente do lido pela V1")

# 4. esquema do banco (só leitura) --------------------------------------------
con <- conectar()
qo <- dbGetQuery(con, "PRAGMA query_only")[[1]]
tabs <- dbGetQuery(con, "SELECT name, type FROM sqlite_master WHERE type IN ('table','view') ORDER BY name")
esq <- rbindlist(lapply(tabs$name, function(t) { z <- dbGetQuery(con, sprintf("PRAGMA table_info('%s')", t))
  data.table(tabela = t, coluna = z$name, tipo = z$type) }))
salvar_csv(esq, E, "esquema_banco")
amostra_lances <- dbGetQuery(con, "SELECT * FROM lances_parser LIMIT 5")
amostra_lic <- dbGetQuery(con, "SELECT * FROM licitantes_parser LIMIT 5")
dbDisconnect(con)
conferir_impressao(antes)
banco$query_only <- qo; banco$tabelas <- nrow(tabs)
salvar_json(banco, E, "banco")

# 5. estrutura dos objetos usados e chaves ----------------------------------
b <- ler_rds("c1_base"); pp <- ler_rds("c1_principal")
est <- list(
  c1_base = list(nomes = names(b), unidades = nrow(b$un), T = b$T, T_out = b$T_out, M0 = mes_txt(b$M0),
                 eventos_detectados = nrow(b$ev_abe), colunas_cp = names(b$cp), compras = nrow(b$cp),
                 compras_com_e = b$cp[!is.na(e), .N]),
  c1_principal = list(nomes = names(pp), eventos_estimados = nrow(pp$r0), AB = pp$AB, eventos_W12 = nrow(pp$r12)),
  preco = list(colunas = names(fst::read_fst(caminho_trab("preco.fst"), to = 1)), linhas = fst::metadata_fst(caminho_trab("preco.fst"))$nrOfRows),
  itens_base = list(colunas = names(fst::read_fst(caminho_trab("itens_base.fst"), to = 1)), linhas = fst::metadata_fst(caminho_trab("itens_base.fst"))$nrOfRows),
  lances_item_etapa = list(colunas = names(fst::read_fst(caminho_trab("lances_item_etapa.fst"), to = 1)), linhas = fst::metadata_fst(caminho_trab("lances_item_etapa.fst"))$nrOfRows),
  licitantes = list(colunas = names(fst::read_fst(caminho_trab("licitantes.fst"), to = 1)), linhas = fst::metadata_fst(caminho_trab("licitantes.fst"))$nrOfRows),
  amostra_lances_banco = names(amostra_lances), amostra_licitantes_banco = names(amostra_lic))
# chaves: item único em preço e itens_base
pr <- ler_trab("preco", c("numero_controle_pncp", "numero_item", "P", "lnP", "e", "e_bruto", "produto", "unidade_norm"))
it <- ler_trab("itens_base", c("numero_controle_pncp", "numero_item"))
chaves <- data.table(
  teste = c("preco: (compra, item) único", "itens_base: (compra, item) único", "preco: P > 0 em todas as linhas",
            "preco: lnP = log(P)", "preco: |e| ≤ 100 ln 10 quando não NA", "preco: e = e_bruto quando e não NA",
            "c1_base: compras únicas", "c1_base: e da compra = média dos itens (amostra 2.000 compras)"),
  ok = c(!anyDuplicated(pr, by = c("numero_controle_pncp", "numero_item")),
         !anyDuplicated(it, by = c("numero_controle_pncp", "numero_item")),
         all(pr$P > 0), isTRUE(all.equal(pr$lnP, log(pr$P))),
         all(abs(pr$e[!is.na(pr$e)]) <= 100 * log(10) + 1e-9),
         isTRUE(all.equal(pr$e[!is.na(pr$e)], pr$e_bruto[!is.na(pr$e)])),
         !anyDuplicated(b$cp$numero_controle_pncp),
         { set.seed(1); s <- sample(b$cp[!is.na(e), numero_controle_pncp], 2000)
           ci <- ler_rds("c1_itens")[numero_controle_pncp %in% s, .(m = mean(e)), by = numero_controle_pncp]
           z <- b$cp[ci, on = "numero_controle_pncp"]; max(abs(z$e - z$m)) < 1e-9 }))
salvar_csv(chaves, E, "chaves_e_unidades")
if (!all(chaves$ok)) criticos <- c(criticos, paste("chave/unidade:", chaves[ok == FALSE, teste]))
unid <- pr[, .N, by = unidade_norm][order(-N)][1:40]
salvar_csv(unid, E, "unidades_mais_frequentes")
est$unidades_variaveis <- c(P = "R$ por unidade de fornecimento (valor unitário homologado)", lnP = "ln(P)",
  e = "100·(ln P − média de ln P das outras UASGs no produto × trimestre) = log-pontos", s = "+1 A→AF; −1 AF→A",
  tau = "log-pontos; > 0 = AF mais caro")
salvar_json(est, E, "estrutura_objetos")
salvar_json(list(criticos = criticos, ok = !length(criticos)), E, "resumo")
fechar_log()
if (length(criticos)) { message("FALHA CRÍTICA: ", paste(criticos, collapse = "; ")); quit(status = 2) }
