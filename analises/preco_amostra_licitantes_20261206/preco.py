"""EXPLORATORIO (fora do protocolo de licitantes): estudo de eventos do PRECO (índice e, 23/11) restrito à amostra com licitantes.
Sem controle por licitantes: só muda a amostra de compras. Pesos de precisão ORIGINAIS de 23/11 (poder.json W6_cmin2) e pesos iguais;
EP por CNPJ (WCR, B = 9.999) como em 23/11.
A) 152 eventos, todas as compras (reproduz −0,0191). B) os 119 eventos de P1, todas as compras. C) os mesmos 119 eventos, só compras com
contagem válida de licitantes (controles: unidades com >= 2 compras cobertas por meia janela). B-C) mesmas trocas e janelas; B* = B com os
controles restritos aos de C em cada evento (mesmas unidades de controle). Testes de diferença pareados por evento, EP por CNPJ."""
import json, sys, time
from pathlib import Path
import numpy as np, pandas as pd
AQ = Path(__file__).resolve().parent
sys.path.insert(0, str(AQ.parent / "p1_entrada_20261206"))
import p1 as P1
import comum as C, motor as Mo, executar as X
T0 = time.time(); log = lambda *a: print(f"[{time.time() - T0:5.0f}s]", *a, flush=True)
VAR = json.loads((C.AQUI / "poder.json").read_text(encoding="utf-8"))["W6_cmin2"]["var_modelo"]
X.VAR = VAR

pn, un, ev, e_main = P1.paineis()
cp = pd.read_pickle(AQ.parent / "p1_entrada_20261206" / "compras_lic.pkl")
cp = cp.merge(pd.read_pickle(C.DADOS / "compras.pkl")[["compra", "e"]], on="compra", how="left")
def painel(z, nome):
    S, Cn = np.zeros((pn.U, pn.M)), np.zeros((pn.U, pn.M))
    np.add.at(S, (z.u.to_numpy(), z.m.to_numpy()), z.e.to_numpy(float)); np.add.at(Cn, (z.u.to_numpy(), z.m.to_numpy()), 1.0)
    pn.P["S_" + nome], pn.P["C_" + nome] = S, Cn
painel(cp[cp.n_ok.notna() & cp.e.notna()], "ec")     # só compras com contagem válida de licitantes
painel(cp[cp.e.notna()], "ek")                       # as mesmas compras candidatas, cobertas ou não
b = dict(W=6, cmin=2, unid=un, ev_todos=ev, guardar_controles=True)
rA, _ = Mo.did_eventos(pn, e_main, y="e", **b)
rK, ctrlK = Mo.did_eventos(pn, e_main, y="ek", **b)
rC, ctrlC = Mo.did_eventos(pn, e_main, y="ec", **b)
g, _, _ = P1.gate_pesos_mde(pn, un, ev, e_main)
k119 = set(rC.k) & set(rA.k)
log("eventos A", len(rA), "C", len(rC), "comuns", len(k119))

# B*: B com os controles de C em cada evento
Cs, Cc = pn.soma("S_ek", 0, 1), None
def delta_ek(u_idx, m):
    pre = pn.soma("S_ek", m - 6, m) / pn.soma("C_ek", m - 6, m); pos = pn.soma("S_ek", m, m + 6) / pn.soma("C_ek", m, m + 6)
    return (pos - pre)[u_idx]
lin = []
for _, r in rC.iterrows():
    cu = ctrlC[r.k].u.to_numpy()
    d_t = delta_ek(int(r.u), int(r.m)); d_c = delta_ek(cu, int(r.m))
    lin.append(d_t - np.nanmean(d_c))
rKs = rC[["k", "u", "m", "tipo", "sinal", "h"]].copy(); rKs["did"] = lin


def ag(r, **k):
    r = r.copy(); r["cnpj"] = X.cl(r, un)
    a = X.agrega(r, un, ic=True, **k)
    f = lambda d: {x: d[x] for x in ("est", "ep", "p_wild", "G", "ic95_wild") if x in d}
    out = {"n": a["n"], "n_A->AF": a.get("n_A->AF"), "n_AF->A": a.get("n_AF->A"), "cnpjs": int(r.cnpj.nunique()),
           "cnpjs_efetivos": P1.efetivos(r.cnpj), "pct": C.pct(a["efeito_AF"]["est"])}
    for kk in ("efeito_AF", "A->AF", "AF->A", "simetria_soma"):
        if kk in a: out[kk] = f(a[kk])
    return out


def pareada(r1, r2, modo):
    """diferença (r1 − r2) do efeito do AF, por evento (mesmos eventos), EP por CNPJ; pesos de precisão de r1 ou iguais."""
    m = r1[["k", "u", "sinal", "did", "h"]].merge(r2[["k", "did"]], on="k", suffixes=("_1", "_2"))
    dif = (m.sinal * (m.did_1 - m.did_2)).to_numpy(float)
    w = None if modo == "iguais" else 1 / np.maximum(VAR["a"] + VAR["b"] * m.h.to_numpy(float), 1e-6)
    o = C.media_inferencia(dif, un.cnpj.reindex(m.u).astype(str).to_numpy(), w, B=9999)
    return {k: o[k] for k in ("est", "ep", "p_wild", "n", "G", "ic95_wild") if k in o}


R = {}
sel = lambda r, ks: r[r.k.isin(ks)]
R["A_152_todas_compras"] = ag(rA)
R["B_119_todas_compras"] = ag(sel(rA, k119))
R["B_excluidos_33_todas_compras"] = ag(rA[~rA.k.isin(k119)])
R["C_119_compras_com_licitantes"] = ag(sel(rC, k119))
R["Bstar_119_mesmos_controles_de_C"] = ag(sel(rKs, k119))
R["pesos_iguais"] = {n: ag(r, modo="iguais") for n, r in [("A", rA), ("B", sel(rA, k119)), ("C", sel(rC, k119)), ("Bstar", sel(rKs, k119))]}
R["testes_diferenca"] = {}
for modo in ("precisao", "iguais"):
    R["testes_diferenca"][modo] = {"C_menos_B (amostra de compras; controles podem mudar)": pareada(sel(rC, k119), sel(rA, k119), modo),
                                   "C_menos_Bstar (mesmos controles; só muda a amostra de compras)": pareada(sel(rC, k119), sel(rKs, k119), modo),
                                   "B_menos_A (só seleção de eventos), medida nos 119": None}
    # seleção de eventos: 119 versus 33 excluídos (diferença entre grupos, EP por CNPJ)
    z = rA.copy(); z["in"] = z.k.isin(k119).astype(float)
    Xg = np.column_stack([np.ones(len(z)), z["in"]]); y = (z.sinal * z.did).to_numpy(float)
    w = None if modo == "iguais" else 1 / np.maximum(VAR["a"] + VAR["b"] * z.h.to_numpy(float), 1e-6)
    o = C.resumo_lin(Xg, y, un.cnpj.reindex(z.u).astype(str).to_numpy(), [0.0, 1.0], w, B=9999, ic=False)
    R["testes_diferenca"][modo]["B_menos_A (só seleção de eventos), medida nos 119"] = None
    R["testes_diferenca"][modo]["119_menos_33_excluidos (efeito do AF, todas as compras)"] = {k: o[k] for k in ("est", "ep", "p_wild", "G")}
for k, v in R.items():
    if isinstance(v, dict) and "efeito_AF" in v:
        log(k, "n", v["n"], "cnpjs", v["cnpjs"], "ef", round(v["cnpjs_efetivos"], 1), "efeito", round(v["efeito_AF"]["est"], 4), f"({v['pct']:.1f}%)",
            "p", round(v["efeito_AF"]["p_wild"], 3), "IC", [round(x, 3) for x in v["efeito_AF"]["ic95_wild"]])
for n, v in R["pesos_iguais"].items(): log("iguais", n, round(v["efeito_AF"]["est"], 4), "p", round(v["efeito_AF"]["p_wild"], 3), "IC", [round(x, 3) for x in v["efeito_AF"]["ic95_wild"]])
for modo, d in R["testes_diferenca"].items():
    for k, v in d.items():
        if v: log("dif", modo, k, {a: (round(x, 4) if isinstance(x, float) else x) for a, x in v.items() if a != "ic95_wild"})
(AQ / "resultados_preco.json").write_text(json.dumps(R, ensure_ascii=False, indent=1, default=float), encoding="utf-8")
log("FIM")
