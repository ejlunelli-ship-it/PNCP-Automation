"""P1, passo 2: desfecho de entrada por compra (so lê bancos; imutaveis; assinatura conferida).
Por compra: itens homologados com lic>0 (status OK) -> ln_lic (media de ln), s1 (parcela com 1), s2 (<=2), med, mx, n_ok."""
import sys, time
from pathlib import Path
import numpy as np, pandas as pd
AQ = Path(__file__).resolve().parent
sys.path.insert(0, str(AQ.parent / "licitantes_cobertura_protocolo_20261205"))
from comum import BANCOS, impressao, buscar
from cobertura_eventos import itens_das_compras, PNCP

imp0 = {m: impressao(p) for m, p in BANCOS.items()}; imp0["pncp"] = impressao(PNCP)
cp = pd.read_pickle(AQ / "compras_candidatas.pkl")
partes, t0 = [], time.time()
ids = np.array_split(cp.compra.to_numpy(), max(1, len(cp) // 5000))
for j, blk in enumerate(ids):
    sub = cp[cp.compra.isin(set(blk))]
    it = itens_das_compras(set(sub.compra)).merge(sub[["compra", "af"]], on="compra").dropna(subset=["idCompra"])
    it["item"] = it["item"].astype(int)
    for af, modo in [(0, "A"), (1, "AF")]:
        g = it[it.af.eq(af)]
        b = buscar(modo, g)[["idCompra", "item", "ok", "lic"]].drop_duplicates(["idCompra", "item"])
        partes.append(g.merge(b, on=["idCompra", "item"], how="left").assign(modo=modo)[["compra", "item", "ok", "lic", "modo"]])
    print(f"bloco {j + 1}/{len(ids)} {(time.time() - t0) / 60:.1f} min", flush=True)
it = pd.concat(partes)
it["ok"] = it.ok.fillna(False).astype(bool)
it.to_pickle(AQ / "itens_lic.pkl")
o = it[it.ok].copy()
o["ln"] = np.log(o.lic)
g = o.groupby("compra")
c = pd.DataFrame({"n_ok": g.size(), "ln_lic": g.ln.mean(), "s1": g.lic.apply(lambda x: (x == 1).mean()),
                  "s2": g.lic.apply(lambda x: (x <= 2).mean()), "med": g.lic.median(), "mx": g.lic.max()}).reset_index()
cp = cp.merge(c, on="compra", how="left")
cp.to_pickle(AQ / "compras_lic.pkl")
imp1 = {m: impressao(p) for m, p in BANCOS.items()}; imp1["pncp"] = impressao(PNCP)
assert imp0 == imp1, "banco mudou"
print("compras:", len(cp), "cobertas:", int(cp.n_ok.notna().sum()), "FIM")
