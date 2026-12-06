"""Por que falta o numero de licitantes nos itens do matching: situacao no registro de download e no banco."""
import sys, glob
from pathlib import Path
import pandas as pd
AQUI = Path(__file__).parent
RAIZ = AQUI.parents[2]
it = pd.read_csv(AQUI / "itens_cobertura_matching.csv.gz", dtype={"idCompra": str})
regs = []
for f in glob.glob(str(RAIZ / "PNCP-Automation" / "registro" / "aberto_*" / "*.csv")):
    d = pd.read_csv(f, dtype=str)
    d["mes_reg"] = Path(f).parent.name.replace("aberto_", "")
    regs.append(d)
r = pd.concat(regs).sort_values("data_hora")
r = r.drop_duplicates("idCompra", keep="last")[["idCompra", "situacao", "motivo", "mes_reg"]]
print("meses no registro do Aberto:", r.mes_reg.min(), r.mes_reg.max(), len(r))
a = it[~it.af].drop_duplicates(["matching", "idCompra", "item"]).merge(r, on="idCompra", how="left")
a["causa"] = "ok: licitantes no banco"
a.loc[~a.ok & a.achado, "causa"] = "no banco, sem licitantes validos (status/0)"
m = ~a.achado
a.loc[m & a.situacao.isna(), "causa"] = "sem linha no registro de download"
a.loc[m & a.situacao.notna() & a.situacao.eq("completo"), "causa"] = "baixado completo, item nao esta no banco"
a.loc[m & a.situacao.notna() & ~a.situacao.eq("completo"), "causa"] = "registro: " + a.motivo.fillna(a.situacao)
a["periodo"] = pd.to_datetime(a.ano.astype(str) + "-01-01").dt.year
for mt, g in a.groupby("matching"):
    print("\n==", mt, len(g), "itens A")
    print(g.causa.value_counts().to_string())
g = a[a.matching.eq("anual_principal")]
print("\nanual_principal por ano e causa"); print(pd.crosstab(g.ano, g.causa).to_string())
g.groupby("causa").size().to_csv(AQUI / "causas_faltantes_A_anual_principal.csv")
a.groupby(["matching", "causa"]).size().rename("itens_A").reset_index().to_csv(AQUI / "causas_faltantes_A.csv", index=False)

# --- refinamento: mes do registro e mes de resultado da lista
lista = pd.read_csv(RAIZ / "PNCP-Automation" / "analises" / "aberto_licitantes_matching_20261123" / "compras_aberto.csv", dtype=str)[["idCompra", "mes"]]
a = a.merge(lista, on="idCompra", how="left")
b = a[a.causa.str.startswith("baixado completo")]
print("\nbaixado completo e nao esta no banco: ano do mes_reg"); print(b.groupby([b.matching, b.mes_reg.str[:4]]).size().unstack(0).to_string())
print("\nmesmo, por mes_reg em 2024-2026 (mensal_desconto e anual_principal)"); print(b[b.mes_reg >= "2024"].groupby(["mes_reg"]).size().to_string())
s = a[a.causa.eq("sem linha no registro de download")]
print("\nsem linha no registro: mes (resultado) por ano"); print(s.groupby([s.matching, s.mes.str[:7]]).size().unstack(0).tail(40).to_string())
b.groupby(["matching", b.mes_reg.str[:7]]).size().rename("itens_A").reset_index().to_csv(AQUI / "baixado_nao_extraido_por_mes.csv", index=False)
