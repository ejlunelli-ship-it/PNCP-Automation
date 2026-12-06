"""P1 (entrada), passo 1: unidades e compras candidatas, SEM ler desfecho (so contagens de modo). Protocolo: licitantes_cobertura_protocolo_20261205/protocolo.md.
Controles candidatos = mesmos criterios de 23/11 (esfera, estavel no modo de partida, sem evento em +-6 meses), com cmin=1 sobre N (todas as compras),
superconjunto dos controles com >=2 compras cobertas."""
import sys
from pathlib import Path
import numpy as np, pandas as pd
TDC = Path(__file__).resolve().parents[1] / "testes_desenho_causal_20261123"
sys.path.insert(0, str(TDC))
import comum as C, motor as Mo
from poder import carregar, eventos_validos

pn, un, ev = carregar()
P = pn.P
P["Nn"] = P["N"]; P["Zz"] = np.zeros_like(P["N"])
e_main = eventos_validos(ev, 6)
k152 = set(pd.read_csv(TDC / "eventos_did.csv").k)
e_main = e_main[e_main.index.isin(k152)]
print("eventos do protocolo de 23/11:", len(e_main))
res, ctrl = Mo.did_eventos(pn, e_main, y="x", Sk="Zz", Ck="Nn", W=6, cmin=1, unid=un, ev_todos=ev,
                           guardar_controles=True, cego=True, perfil=False)
print("eventos com janela e >=5 controles candidatos:", len(res), res.tipo.value_counts().to_dict())
# janelas por unidade candidata
jan = []
for k, c in ctrl.items():
    m = int(res.loc[res.k == k, "m"].iloc[0])
    for u in c.u: jan.append((int(u), m - 6, m + 5))
    jan.append((int(res.loc[res.k == k, "u"].iloc[0]), m - 6, m + 5))
jan = pd.DataFrame(jan, columns=["u", "m0", "m1"])
print("unidades candidatas:", jan.u.nunique(), "pares unidade-evento:", len(jan))
cp = pd.read_pickle(C.DADOS / "compras.pkl")
cp = cp[cp.e.notna() & cp.af.isin([0, 1])][["compra", "u", "cnpj", "af", "m", "esfera"]]
m = cp.merge(jan, on="u"); m = m[(m.m >= m.m0) & (m.m <= m.m1)].drop_duplicates("compra")
print("compras candidatas:", len(m), m.af.value_counts().to_dict(), "meses", m.m.min(), m.m.max())
m[["compra", "u", "cnpj", "af", "m", "esfera"]].to_pickle(Path(__file__).parent / "compras_candidatas.pkl")
res[["k", "u", "m", "tipo"]].to_csv(Path(__file__).parent / "eventos_candidatos.csv", index=False)
