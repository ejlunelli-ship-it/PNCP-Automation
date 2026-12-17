# =============================================================================
# 02_extrair.R — extração única do pncp_v3.db para arquivos de trabalho (fst)
#
# Lê o banco UMA vez (somente leitura) e grava em trabalho/:
#   compras.fst            todas as compras (as duas fontes), campos de compra
#   compras_agregados.fst  agregados dos itens por compra (as duas fontes)
#   itens_parte_NNNN.fst   itens da fonte dados_abertos (Compras.gov.br),
#                          registro_principal = 1, em lotes da varredura
#   itens_desc_parte_NNNN.fst  descrição resumida desses itens (texto, separado)
#   parser.fst             campos dos PDFs (parser 2.1.0) ligados ao item
#                          (numero_controle_pncp, numero_item) pela integração
#   extracao_meta.json     impressão digital do banco, contagens e tempos
#
# Nada aqui compara modos; é só leitura e tipagem. As regras de amostra ficam
# em 03_preparar.R.
# =============================================================================
source("R/00_config.R")
abrir_log("02_extrair")
imp <- impressao_banco(); msg("banco: ", toJSON(imp, auto_unbox = TRUE))
con <- conectar()
meta <- list(banco_antes = imp, inicio = format(Sys.time()))

ler <- function(sql, lote = 500000L) {
  t0 <- Sys.time()
  rs <- dbSendQuery(con, sql); on.exit(dbClearResult(rs))
  partes <- list(); k <- 0L
  repeat {
    p <- dbFetch(rs, n = lote)
    if (!nrow(p)) break
    k <- k + 1L; partes[[k]] <- as.data.table(p)
    if (k %% 4L == 0L) msg(sprintf("  ... %s linhas", format(sum(sapply(partes, nrow)), big.mark = ".")))
  }
  r <- rbindlist(partes); rm(partes); gc(FALSE)
  msg(sprintf("consulta: %s linhas em %.1f min", format(nrow(r), big.mark = "."),
              as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  r
}

# ---------------------------------------------------------------------------
# 1. Compras
# ---------------------------------------------------------------------------
if (!existe_trab("compras")) {
  co <- ler("select numero_controle_pncp, id_compra, uasg, numero_compra, ano_compra, orgao_cnpj,
                    esfera, poder, uf, municipio, codigo_ibge, modalidade_nome, modo_disputa, srp,
                    existe_resultado, valor_total_estimado, valor_total_homologado,
                    data_publicacao, data_abertura_proposta, fonte, usuario_nome, codigo_unidade,
                    situacao_compra
             from compras")
  salvar_trab(co, "compras")
  meta$compras <- nrow(co); rm(co); gc(FALSE)
}

# ---------------------------------------------------------------------------
# 2 e 3. Uma única varredura sequencial da tabela itens (HD externo: evita
# acesso aleatório). "CROSS JOIN" força o SQLite a percorrer itens por fora e a
# buscar a compra pela chave primária (compras cabe no cache).
#  - todas as fontes: agregados por compra (somados entre lotes no fim);
#  - fonte dados_abertos: detalhe do item em partes itens_parte_NNNN.fst e a
#    descrição em itens_desc_parte_NNNN.fst.
# ---------------------------------------------------------------------------
if (!existe_trab("compras_agregados")) {
  unlink(list.files(DIR_TRAB, "^itens(_desc)?_parte_\\d+\\.fst$", full.names = TRUE))
  t0 <- Sys.time()
  rs <- dbSendQuery(con, "
    select i.id, i.numero_controle_pncp, i.numero_item, i.uasg_item, i.cod_item_catalogo,
           i.material_ou_servico, i.codigo_classe, i.codigo_grupo, i.codigo_pdm, i.unidade_medida,
           i.criterio_julgamento, i.tipo_beneficio, i.numero_grupo, i.orcamento_sigiloso,
           i.situacao_item, i.homologado, i.quantidade, i.valor_unitario_estimado, i.tem_resultado,
           i.quantidade_resultado, i.valor_unitario_resultado, i.data_resultado, i.data_atualizacao,
           i.cod_fornecedor,
           case when c.fonte = 'dados_abertos' then i.descricao_resumida end descricao_resumida,
           c.fonte
    from itens i cross join compras c on c.numero_controle_pncp = i.numero_controle_pncp
    where i.registro_principal = 1")
  aggs <- list(); k <- 0L; n_tot <- 0; n_da <- 0
  repeat {
    p <- dbFetch(rs, n = 500000L)
    if (!nrow(p)) break
    setDT(p); k <- k + 1L; n_tot <- n_tot + nrow(p)
    aggs[[k]] <- p[, .(n_itens = .N,
                       n_material = sum(material_ou_servico == "M", na.rm = TRUE),
                       n_sigiloso = sum(orcamento_sigiloso == 1, na.rm = TRUE),
                       n_sigiloso_nulo = sum(is.na(orcamento_sigiloso)),
                       n_maior_desconto = sum(grepl("desconto", criterio_julgamento, ignore.case = TRUE)),
                       n_exclusiva = sum(grepl("exclusiv", tipo_beneficio, ignore.case = TRUE)),
                       n_cota = sum(grepl("cota", tipo_beneficio, ignore.case = TRUE)),
                       valor_estimado_itens = sum(fifelse(quantidade > 0 & valor_unitario_estimado > 0,
                                                          quantidade * valor_unitario_estimado, 0), na.rm = TRUE),
                       n_homologado = sum(situacao_item == "Homologado", na.rm = TRUE),
                       n_fracassado = sum(situacao_item == "Fracassado", na.rm = TRUE),
                       n_deserto = sum(situacao_item == "Deserto", na.rm = TRUE),
                       n_andamento = sum(situacao_item == "Em andamento", na.rm = TRUE),
                       n_catalogo = sum(cod_item_catalogo > 0, na.rm = TRUE)),
                   by = numero_controle_pncp]
    da <- p[fonte == "dados_abertos"]; rm(p)
    if (nrow(da)) {
      n_da <- n_da + nrow(da)
      write_fst(da[, .(id, descricao_resumida)], file.path(DIR_TRAB, sprintf("itens_desc_parte_%04d.fst", k)), 60)
      da[, c("descricao_resumida", "fonte") := NULL]
      write_fst(da, file.path(DIR_TRAB, sprintf("itens_parte_%04d.fst", k)), 60)
    }
    rm(da); gc(FALSE)
    if (k %% 5L == 0L) msg(sprintf("  lote %d: %s itens lidos (%s do Compras.gov.br); %.1f min",
                                   k, format(n_tot, big.mark = "."), format(n_da, big.mark = "."),
                                   as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  }
  dbClearResult(rs)
  ag <- rbindlist(aggs); rm(aggs)
  ag <- ag[, lapply(.SD, sum), by = numero_controle_pncp]
  ag[, n_decidido := n_homologado + n_fracassado + n_deserto]
  ag[valor_estimado_itens == 0, valor_estimado_itens := NA]
  salvar_trab(ag, "compras_agregados")
  meta$itens_lidos <- n_tot; meta$itens_dados_abertos <- n_da; meta$lotes <- k
  meta$compras_agregados <- nrow(ag); rm(ag); gc(FALSE)
  msg(sprintf("varredura de itens concluída em %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins"))))
}

# ---------------------------------------------------------------------------
# 4. Parser (PDFs) ligado ao item
# ---------------------------------------------------------------------------
if (!existe_trab("parser")) {
  pa <- ler("select g.numero_controle_pncp, g.numero_item, g.status status_integracao,
                    e.parser_rowid, e.uasg uasg_pdf, e.numero_compra numero_compra_pdf, e.item item_pdf,
                    e.esfera esfera_pdf, e.uf uf_pdf, e.pasta pasta_pdf,
                    e.origem_banco, e.modo_disputa modo_pdf, e.criterio_julgamento_item, e.tipo_relatorio,
                    e.situacao_item situacao_pdf, e.resultado resultado_pdf, e.grupo grupo_pdf,
                    e.valor_estimado, e.melhor_lance_modo_aberto, e.melhor_lance_modo_fechado,
                    e.melhor_lance_modo_aberto_validos, e.melhor_lance_modo_fechado_validos,
                    e.melhor_lance_desempate, e.lance_aceito, e.valor_negociado_aceito,
                    e.quantidade_fornecedores, e.quantidade_licitantes, e.quantidade_desclassificados,
                    e.lances_excluidos, e.lider_aberto_lance_fechado, e.reinicios_etapa_fechada,
                    e.cnpj_melhor_lance_aberto, e.cnpj_fornecedor_lance_aceito, e.situacao_lance_aceito,
                    e.status_extracao, e.versao_parser, e.usou_ocr
             from extracao_parser e cross join integracao_parser g
               on g.parser_rowid = e.parser_rowid and g.origem_banco = e.origem_banco")
  salvar_trab(pa, "parser")
  meta$parser <- nrow(pa)
  meta$parser_status_integracao <- as.list(table(pa$status_integracao))
  rm(pa); gc(FALSE)
}

dbDisconnect(con)
conferir_impressao(imp)
meta$fim <- format(Sys.time()); meta$banco_depois <- impressao_banco()
meta$sessao <- capture.output(sessionInfo())
old <- file.path(DIR_TRAB, "extracao_meta.json")
write_json(meta, old, auto_unbox = TRUE, pretty = TRUE)
fechar_log()
