"""Junta o número de licitantes à amostra de preços da análise do sigilo. Saída: D:/efeito_licitantes_trabalho/precos_lic.parquet."""
import json, os
import numpy as np, pandas as pd
T = "D:/efeito_licitantes_trabalho"; S = "D:/efeito_sigilo_trabalho"
RES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "resultados"); os.makedirs(RES, exist_ok=True)
p = pd.read_parquet(f"{S}/precos.parquet")
p["numero_item"] = p.numero_item.astype(float)
lic = pd.read_parquet(f"{T}/lic.parquet")
n0 = len(p)
p = p.merge(lic, on=["ncp", "numero_item"], how="inner")
p["ln_lic"] = np.log(p.lic)
p["alta"] = (p.lic >= 6).astype(int)
p["faixa_lic"] = pd.cut(p.lic, [0, 1, 2, 5, 10, 10 ** 9], labels=["1", "2", "3-5", "6-10", ">10"]).astype(str)
p = p.drop(columns=["D4", "modo_disputa"], errors="ignore")
funil = [("itens com preço (análise do sigilo)", n0), ("com licitantes ligados", len(p)),
         ("com D2", int(p.D2.notna().sum())), ("com D1", int(p.D1.notna().sum()))]
p.to_parquet(f"{T}/precos_lic.parquet", index=False)
pd.DataFrame(funil, columns=["etapa", "itens"]).to_csv(f"{RES}/funil.csv", index=False)
print(funil)
print(p.groupby("modo_banco").lic.describe().to_string()); print("alta", p.alta.mean(), "mediana", p.lic.median())
print(p.groupby("ano").size().to_dict())
