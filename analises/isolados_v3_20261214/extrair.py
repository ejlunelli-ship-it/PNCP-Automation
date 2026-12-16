"""Extrai de D:/pncp_v3.db (somente leitura) os itens do Compras.gov.br e os campos do parser, para os testes isolados.

Escrito do zero em 14/12/2026 (protocolo.md: nada dos estudos anteriores é reaproveitado).
Saídas em D:/isolados_v3_trabalho/: itens.parquet e parser.parquet. Guarda tamanho/mtime do banco antes e depois.
"""
import json
import os
import sqlite3
import time

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq

BANCO = "D:/pncp_v3.db"
SAIDA = "D:/isolados_v3_trabalho"
TEXTO = {"ncp", "uasg", "catmat_txt", "ms", "unid", "criterio", "beneficio", "situacao_item", "data_resultado",
         "cnpj", "esfera", "uf", "modo", "data_publicacao", "classe_txt"}

SQL_ITENS = """
SELECT i.numero_controle_pncp AS ncp, i.numero_item AS numero_item, COALESCE(i.uasg_item, c.uasg) AS uasg,
       CAST(i.cod_item_catalogo AS TEXT) AS catmat_txt, i.material_ou_servico AS ms, CAST(i.codigo_classe AS TEXT) AS classe_txt,
       i.unidade_medida AS unid, i.criterio_julgamento AS criterio, i.tipo_beneficio AS beneficio,
       i.orcamento_sigiloso AS sigilo, i.situacao_item AS situacao_item, i.quantidade AS quantidade,
       i.valor_unitario_estimado AS estimado, i.valor_unitario_resultado AS valor_hom,
       c.orgao_cnpj AS cnpj, c.esfera AS esfera, c.uf AS uf, c.modo_disputa AS modo, c.srp AS srp,
       c.valor_total_estimado AS vte, c.data_publicacao AS data_publicacao
FROM itens i JOIN compras c ON c.numero_controle_pncp = i.numero_controle_pncp
WHERE c.fonte = 'dados_abertos' AND i.registro_principal = 1
"""

SQL_PARSER = """
SELECT ip.numero_controle_pncp AS ncp, ip.numero_item AS numero_item, ip.parser_rowid AS parser_rowid,
       e.origem_banco AS origem, e.modo_disputa AS modo_pdf, e.status_extracao AS status_pdf,
       e.quantidade_fornecedores AS lic, e.melhor_lance_modo_aberto AS lance_aberto,
       e.melhor_lance_modo_fechado AS lance_fechado
FROM integracao_parser ip JOIN extracao_parser e ON e.parser_rowid = ip.parser_rowid
WHERE ip.status = 'associado'
"""


def impressao():
    s = os.stat(BANCO)
    return {"tamanho": s.st_size, "mtime_ns": s.st_mtime_ns}


def para_parquet(con, sql, arq, texto, tam=250_000):
    escritor, n = None, 0
    for bloco in pd.read_sql_query(sql, con, chunksize=tam):
        for col in bloco.columns:
            if col in texto:
                bloco[col] = bloco[col].astype("string")
            else:
                bloco[col] = pd.to_numeric(bloco[col], errors="coerce").astype("float64")
        tab = pa.Table.from_pandas(bloco, preserve_index=False)
        if escritor is None:
            escritor = pq.ParquetWriter(arq, tab.schema)
        escritor.write_table(tab.cast(escritor.schema))
        n += len(bloco)
        print(os.path.basename(arq), n, flush=True)
    escritor.close()
    return n


def main():
    os.makedirs(SAIDA, exist_ok=True)
    antes = impressao()
    t0 = time.time()
    con = sqlite3.connect(f"file:{BANCO}?mode=ro&immutable=1", uri=True)
    n_i = para_parquet(con, SQL_ITENS, f"{SAIDA}/itens.parquet", TEXTO)
    t1 = time.time()
    n_p = para_parquet(con, SQL_PARSER, f"{SAIDA}/parser.parquet", {"ncp", "origem", "modo_pdf", "status_pdf"})
    con.close()
    depois = impressao()
    meta = {"banco": BANCO, "antes": antes, "depois": depois, "inalterado": antes == depois, "itens": n_i,
            "parser_associado": n_p, "segundos_itens": round(t1 - t0), "segundos_total": round(time.time() - t0),
            "extraido_em": time.strftime("%Y-%m-%d %H:%M:%S")}
    json.dump(meta, open(f"{SAIDA}/extracao_meta.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(meta)


if __name__ == "__main__":
    main()
