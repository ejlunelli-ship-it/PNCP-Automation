"""Diagnósticos descritivos da amostra comum e influência institucional."""
from pathlib import Path
import sys
import numpy as np
import pandas as pd

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "analises" / "testes_desenho_causal_20261123"))
import comum as C

it = pd.read_pickle(ROOT / "dados" / "sensibilidade_construcao_indice_20261124" / "indices_itens_comuns.pkl")
comp = pd.read_pickle(C.DADOS / "compras.pkl")
it = it.merge(comp[["compra", "modo"]] if "modo" in comp else comp[["compra", "af"]], on="compra", how="left", validate="many_to_one")
it["modo_analise"] = it["modo"] if "modo" in it else np.where(it.af, "AF", "A")
for v in ("A2", "A3", "B2", "B5"):
    it["dif_" + v] = it[v] - it.A1
vars_ = ["A2", "A3", "B2", "B5"]
vol = it.groupby("u").size()
lim = vol.quantile(.9)
it["uasg_volume_alto"] = it.u.map(vol).ge(lim)
it["celula_poucas_uasgs"] = it.k_out.eq(3)
it["celula_poucos_itens"] = it.n_out.le(10)
it["dispersao_alta"] = it.sd_g.gt(.8)
it["medicamentos"] = it.med.astype(bool)
prod_freq = it.groupby("prod").size()
it["produto_raro"] = it["prod"].map(prod_freq).le(prod_freq.quantile(.25))
rows = []
for dim in ("modo_analise", "uasg_volume_alto", "celula_poucas_uasgs", "celula_poucos_itens", "dispersao_alta", "medicamentos", "produto_raro"):
    for key, g in it.groupby(dim, dropna=False):
        for v in vars_:
            rows.append({"dimensao":dim, "grupo":str(key), "variante":v, "itens":len(g), "compras":g.compra.nunique(),
                         "uasgs":g.u.nunique(), "produtos":g["prod"].nunique(), "trimestres":g.tri.nunique(),
                         "dif_media_indice_vs_A1":g["dif_"+v].mean(), "dif_mediana_indice_vs_A1":g["dif_"+v].median()})
pd.DataFrame(rows).to_csv(HERE/"tabelas"/"diagnosticos_composicao.csv",index=False,encoding="utf-8-sig")

influence = []
for v in ["A1", "A2", "A3", "B2", "B5"]:
    d=pd.read_csv(HERE/"tabelas"/f"eventos_{v}.csv",dtype={"cnpj":str})
    y=d.sinal*d.did
    base=np.average(y,weights=d.w)
    for org in d.cnpj.unique():
        keep=d.cnpj.ne(org)
        leave=np.average(y[keep],weights=d.w[keep])
        influence.append({"variante":v,"cnpj_excluido":org,"eventos_excluidos":int((~keep).sum()),
                          "coef_sem_orgao_lp":100*leave,"variacao_vs_total_lp":100*(leave-base)})
pd.DataFrame(influence).to_csv(HERE/"tabelas"/"influencia_orgaos.csv",index=False,encoding="utf-8-sig")
print("diagnosticos_concluidos", len(it), len(rows), len(influence))
