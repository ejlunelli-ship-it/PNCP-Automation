"""Extrai do D:/pncp_v2.db (somente leitura) os itens do Compras.gov.br (fonte dados_abertos) para a análise do sigilo.

Saídas em D:/efeito_sigilo_trabalho/: itens.parquet (todos os itens, registro_principal = 1) e parser.parquet
(campos do PDF para os itens associados). Guarda tamanho e mtime do banco antes e depois.
"""
import json
import os
import sqlite3
import time

import pandas as pd

BANCO = "D:/pncp_v2.db"
SAIDA = "D:/efeito_sigilo_trabalho"


def impressao():
    s = os.stat(BANCO)
    return {"tamanho": s.st_size, "mtime_ns": s.st_mtime_ns}


SQL_ITENS = """
SELECT i.numero_controle_pncp AS ncp, i.numero_item, i.uasg_item, i.cod_item_catalogo AS catmat,
       i.material_ou_servico AS ms, i.codigo_classe AS classe, i.codigo_pdm AS pdm, i.unidade_medida AS unid,
       i.criterio_julgamento AS criterio, i.tipo_beneficio AS beneficio, i.orcamento_sigiloso AS sigilo,
       i.situacao_item, i.homologado, i.quantidade, i.valor_unitario_estimado AS estimado,
       i.tem_resultado, i.valor_unitario_resultado AS homologado_valor, i.data_resultado, i.cod_fornecedor,
       c.uasg, c.orgao_cnpj AS cnpj, c.esfera, c.poder, c.uf, c.modo_disputa AS modo, c.srp,
       c.valor_total_estimado AS vte_compra, c.data_publicacao, c.data_abertura_proposta
FROM compras c JOIN itens i ON i.numero_controle_pncp = c.numero_controle_pncp
WHERE c.fonte = 'dados_abertos' AND i.registro_principal = 1
"""

SQL_PARSER = """
SELECT ip.numero_controle_pncp AS ncp, ip.numero_item, e.quantidade_fornecedores AS n_forn,
       e.melhor_lance_modo_aberto AS lance_aberto, e.melhor_lance_modo_fechado AS lance_fechado,
       e.melhor_lance_modo_aberto_validos AS lance_aberto_val, e.melhor_lance_modo_fechado_validos AS lance_fechado_val,
       e.valor_estimado AS estimado_pdf, e.lance_aceito, e.valor_negociado_aceito, e.quantidade_desclassificados,
       e.modo_disputa AS modo_pdf, e.status_extracao, e.criterio_julgamento_item AS criterio_pdf
FROM integracao_parser ip JOIN extracao_parser e ON e.rowid = ip.parser_rowid
WHERE ip.status = 'associado'
"""


def main():
    os.makedirs(SAIDA, exist_ok=True)
    antes = impressao()
    con = sqlite3.connect(f"file:{BANCO}?mode=ro", uri=True)
    t = time.time()
    # grava bloco a bloco (memória limitada: 8 GB na máquina); esquema fixo em texto/float
    import pyarrow as pa
    import pyarrow.parquet as pq
    texto = ("ncp", "uasg_item", "catmat", "ms", "classe", "pdm", "unid", "criterio", "beneficio", "situacao_item",
             "data_resultado", "cod_fornecedor", "uasg", "cnpj", "esfera", "poder", "uf", "modo", "data_publicacao",
             "data_abertura_proposta")
    escritor, n_itens = None, 0
    for bloco in pd.read_sql_query(SQL_ITENS, con, chunksize=200_000):
        for col in bloco.columns:
            bloco[col] = bloco[col].astype("string") if col in texto else pd.to_numeric(bloco[col], errors="coerce").astype("float64")
        tab = pa.Table.from_pandas(bloco, preserve_index=False)
        if escritor is None:
            escritor = pq.ParquetWriter(f"{SAIDA}/itens.parquet", tab.schema)
        escritor.write_table(tab.cast(escritor.schema))
        n_itens += len(bloco)
        print("itens", n_itens, flush=True)
        del bloco, tab
    escritor.close()
    t1 = time.time() - t
    p = pd.read_sql_query(SQL_PARSER, con)
    p.to_parquet(f"{SAIDA}/parser.parquet", index=False)
    con.close()
    depois = impressao()
    meta = {"banco": BANCO, "antes": antes, "depois": depois, "inalterado": antes == depois, "itens": n_itens,
            "parser": len(p), "segundos_itens": t1, "segundos_total": time.time() - t,
            "extraido_em": time.strftime("%Y-%m-%d %H:%M:%S")}
    with open(f"{SAIDA}/extracao_meta.json", "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(meta)


if __name__ == "__main__":
    main()
