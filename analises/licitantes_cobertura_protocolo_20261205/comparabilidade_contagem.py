"""Auditoria: a contagem de licitantes tem o mesmo significado no Aberto e no AF?
Compara, nos itens dos matchings (A e AF) achados nos bancos, quantidade_fornecedores (tabela de propostas) com
quantidade_licitantes (propostas U lances, so no Aberto 2.1.0) e descreve as distribuicoes. NAO estima efeito."""
import sqlite3, sys
from pathlib import Path
import numpy as np, pandas as pd
sys.path.insert(0, str(Path(__file__).parent))
from comum import BANCOS, buscar, impressao
AQUI = Path(__file__).parent
imp0 = {m: impressao(p) for m, p in BANCOS.items()}
it = pd.read_csv(AQUI / "itens_cobertura_matching.csv.gz", dtype={"idCompra": str})
it = it[it.matching.eq("anual_simples")].drop_duplicates(["idCompra", "item", "af"])
a = it[~it.af & it.ok]
b = buscar("A", a[["idCompra", "item"]])
b["lic2"] = pd.to_numeric(b.quantidade_licitantes, errors="coerce")
out = {"A_itens": len(b), "igual_fornecedores_licitantes_pct": round(100 * (b.lic == b.lic2).mean(), 2),
       "licitantes_maior_pct": round(100 * (b.lic2 > b.lic).mean(), 2), "licitantes_menor_pct": round(100 * (b.lic2 < b.lic).mean(), 2),
       "dif_media": round(float((b.lic2 - b.lic).mean()), 3)}
q = [1, 5, 25, 50, 75, 95, 99]
dist = {}
f = it[it.af & it.ok]
bf = buscar("AF", f[["idCompra", "item"]])
for nome, s in [("A (quantidade_fornecedores)", b.lic), ("A (quantidade_licitantes)", b.lic2), ("AF (quantidade_fornecedores)", bf.lic)]:
    dist[nome] = {"n": int(s.notna().sum()), "media": round(float(s.mean()), 2), "dp": round(float(s.std()), 2),
                  **{f"p{x}": float(s.quantile(x / 100)) for x in q}, "pct_1": round(100 * float((s == 1).mean()), 1)}
pd.DataFrame(dist).T.to_csv(AQUI / "comparabilidade_distribuicao.csv")
pd.Series(out).to_csv(AQUI / "comparabilidade_A_fornecedores_vs_licitantes.csv", header=["valor"])
assert imp0 == {m: impressao(p) for m, p in BANCOS.items()}
print(out); print(pd.DataFrame(dist).T.to_string())
