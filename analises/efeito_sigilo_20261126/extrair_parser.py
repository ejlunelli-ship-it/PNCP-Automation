"""Extrai só o parser.parquet (campos do PDF), em blocos, do D:/pncp_v2.db em somente leitura.

Restringe aos ncp do Compras.gov.br presentes em itens.parquet (fonte dados_abertos) para economizar memória.
Atualiza extracao_meta.json com a impressão do banco antes e depois.
"""
import json
import os
import sqlite3
import time

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq

from extrair import BANCO, SAIDA, SQL_PARSER, impressao

TEXTO = ("ncp", "modo_pdf", "status_extracao", "criterio_pdf")


def main():
    antes = impressao()
    ncps = set(pq.read_table(f"{SAIDA}/itens.parquet", columns=["ncp"]).column("ncp").unique().to_pylist())
    con = sqlite3.connect(f"file:{BANCO}?mode=ro", uri=True)
    t = time.time()
    escritor, n, lidos = None, 0, 0
    for bloco in pd.read_sql_query(SQL_PARSER, con, chunksize=200_000):
        lidos += len(bloco)
        bloco = bloco[bloco.ncp.isin(ncps)].copy()
        for col in bloco.columns:
            bloco[col] = bloco[col].astype("string") if col in TEXTO else pd.to_numeric(bloco[col], errors="coerce").astype("float64")
        tab = pa.Table.from_pandas(bloco, preserve_index=False)
        if escritor is None:
            escritor = pq.ParquetWriter(f"{SAIDA}/parser.parquet", tab.schema)
        escritor.write_table(tab.cast(escritor.schema))
        n += len(bloco)
        print("parser lidos", lidos, "mantidos", n, flush=True)
    escritor.close()
    con.close()
    depois = impressao()
    arq = f"{SAIDA}/extracao_meta.json"
    meta = json.load(open(arq, encoding="utf-8")) if os.path.exists(arq) else {}
    meta["parser_extracao"] = {"antes": antes, "depois": depois, "inalterado": antes == depois, "lidos": lidos,
                               "mantidos_dados_abertos": n, "segundos": time.time() - t,
                               "extraido_em": time.strftime("%Y-%m-%d %H:%M:%S")}
    with open(arq, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=2)
    print(meta["parser_extracao"])


if __name__ == "__main__":
    main()
