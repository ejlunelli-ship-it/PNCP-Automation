"""P1 (protocolo licitantes_cobertura_protocolo_20261205, aprovado 06/12/2026): entrada (ln licitantes) no estudo de eventos.
Uso (de qualquer pasta, python -I): p1.py --gate   (contagens, gate, pesos e MDE; NAO le desfecho da unidade tratada)
                                      p1.py --estimar (estimacao completa, apos o gate)"""
import json, sys, time
from pathlib import Path
import numpy as np, pandas as pd
AQ = Path(__file__).resolve().parent
TDC = AQ.parents[0] / "testes_desenho_causal_20261123"
sys.path.insert(0, str(TDC))
import comum as C, motor as Mo
from poder import carregar, eventos_validos
import executar as X                      # agrega, teste_conjunto, holm (importar nao executa nada)

W, CMIN = 6, 2
GATE = {"eventos": 90, "cnpjs": 45, "efetivos": 15}
T0 = time.time()
log = lambda *a: print(f"[{time.time() - T0:5.0f}s]", *a, flush=True)


def paineis():
    pn, un, ev = carregar()
    cp = pd.read_pickle(AQ / "compras_lic.pkl")
    it = pd.read_pickle(AQ / "itens_lic.pkl")
    ni = it.groupby("compra").size().rename("n_it").reset_index()
    cp = cp.merge(ni, on="compra", how="left")
    cp["ln_it"] = np.log(cp.n_it.clip(lower=1))
    U, M = pn.U, pn.M
    for y in ["ln_lic", "s1", "s2", "med", "mx", "ln_it"]:
        z = cp[cp.n_ok.notna()]
        S, Cn = np.zeros((U, M)), np.zeros((U, M))
        np.add.at(S, (z.u.to_numpy(), z.m.to_numpy()), z[y].to_numpy(float))
        np.add.at(Cn, (z.u.to_numpy(), z.m.to_numpy()), 1.0)
        pn.P[f"S_{y}"], pn.P[f"C_{y}"] = S, Cn
        pn._cs.pop(f"S_{y}", None); pn._cs.pop(f"C_{y}", None)
    k152 = set(pd.read_csv(TDC / "eventos_did.csv").k)
    e_main = eventos_validos(ev, W)
    e_main = e_main[e_main.index.isin(k152)]
    return pn, un, ev, e_main


def efetivos(s):
    p = s.value_counts(normalize=True)
    return float(1 / (p ** 2).sum())


def gate_pesos_mde(pn, un, ev, e_main):
    res, ctrl = Mo.did_eventos(pn, e_main, y="ln_lic", W=W, cmin=CMIN, unid=un, ev_todos=ev, guardar_controles=True,
                               cego=True, perfil=False)
    res["cnpj"] = un.cnpj.reindex(res.u).to_numpy()
    g = {"eventos": int(len(res)), "cnpjs": int(res.cnpj.nunique()), "efetivos": efetivos(res.cnpj),
         "por_tipo": res.groupby("tipo").agg(n=("k", "size"), cnpjs=("cnpj", "nunique")).to_dict("index"),
         "efetivos_por_tipo": {t: efetivos(z.cnpj) for t, z in res.groupby("tipo")},
         "controles_por_evento": {"min": int(res.n_controles.min()), "mediana": float(res.n_controles.median()),
                                  "max": int(res.n_controles.max())},
         "eventos_perdidos_vs_152": int(len(e_main) - len(res))}
    g["passa"] = bool(g["eventos"] >= GATE["eventos"] and g["cnpjs"] >= GATE["cnpjs"] and g["efetivos"] >= GATE["efetivos"])
    dev = pd.concat([c.assign(k=k) for k, c in ctrl.items()], ignore_index=True)
    dev["cnpj"] = un.cnpj.reindex(dev.u).to_numpy()
    Xm = np.column_stack([np.ones(len(dev)), dev.h])
    a, b = np.linalg.lstsq(Xm, dev.dev ** 2, rcond=None)[0]
    var = {"a": float(a), "b": float(b)}
    res["var"] = np.maximum(a + b * res.h, 1e-6)
    num = den = 0.0
    for (k, gg), z in dev.groupby(["k", "cnpj"]):
        if len(z) > 1:
            s = z.dev.sum(); num += s ** 2 - (z.dev ** 2).sum(); den += (len(z) - 1) * (z.dev ** 2).sum()
    icc = num / den if den > 0 else 0.0
    n = len(res)
    ng = res.groupby("cnpj").size()
    deff = 1 + icc * ((ng ** 2).sum() / n - 1)
    ep_w = float(np.sqrt(1 / (1 / res["var"]).sum()))
    mde = {"var_modelo": var, "icc_cnpj": float(icc), "deff": float(deff), "dp_placebo": float(dev.dev.std()),
           "EP_precisao": ep_w, "EMD_lp_precisao_agrupado": float(2.8 * ep_w * np.sqrt(deff)),
           "EMD_pct_precisao_agrupado": C.pct(-2.8 * ep_w * np.sqrt(deff)),
           "EMD_pct_precisao_agrupado_sinal_oposto": C.pct(2.8 * ep_w * np.sqrt(deff))}
    return g, mde, var


def main():
    modo = sys.argv[1] if len(sys.argv) > 1 else "--gate"
    pn, un, ev, e_main = paineis()
    log("painel pronto; eventos:", len(e_main))
    g, mde, var = gate_pesos_mde(pn, un, ev, e_main)
    out = {"gate": g, "limiares": GATE, "pesos_e_mde": mde,
           "nota": "so controles (unidades estaveis); desfecho da unidade tratada nao lido"}
    (AQ / "gate_mde.json").write_text(json.dumps(out, ensure_ascii=False, indent=1, default=float), encoding="utf-8")
    log("GATE", json.dumps(g, default=float)); log("MDE", json.dumps(mde, default=float))
    if modo == "--gate":
        return
    if not g["passa"]:
        sys.exit("gate NAO atendido: nao estimar")
    estimar(pn, un, ev, e_main, var)


def estimar(pn, un, ev, e_main, var):
    X.VAR = var
    R = {"var_pesos": var}
    base = dict(W=W, cmin=CMIN, unid=un, ev_todos=ev)
    res, ctrl = Mo.did_eventos(pn, e_main, y="ln_lic", guardar_controles=True, **base)
    res["cnpj"] = X.cl(res, un)
    res["w_prec"] = 1 / np.maximum(var["a"] + var["b"] * res.h, 1e-6)
    X.WK.update(dict(zip(res.k, res.w_prec)))
    R["principal"] = X.agrega(res, un)
    R["principal_pesos_iguais"] = X.agrega(res, un, modo="iguais")
    log("principal", {k: (round(v["est"], 4), round(v["p_wild"], 4)) for k, v in R["principal"].items() if isinstance(v, dict) and "est" in v})
    bins = [c for c in res.columns if c.startswith("b")]
    R["perfil"] = {c: X.agrega(res, un, c, ic=False) for c in bins}
    R["F1_pre_tendencia"] = X.teste_conjunto(res, un, [c for c in bins if int(c[1:]) < -1])
    # F2 simetria: esta em R['principal']['simetria_soma']
    # aleatorizacao
    rng = np.random.default_rng(20261206)
    ks = list(res.k); devs = [ctrl[k].dev.to_numpy() for k in ks]
    sig, tipo, wr = res.sinal.to_numpy(), res.tipo.to_numpy(), res.w_prec.to_numpy()
    draws = np.array([[d[rng.integers(len(d))] for d in devs] for _ in range(5000)])
    ri = {}
    for nome, msk, s in [("efeito_AF", np.ones(len(ks), bool), sig), ("A->AF", tipo == "A->AF", np.ones(len(ks))),
                         ("AF->A", tipo == "AF->A", np.ones(len(ks)))]:
        ww = wr[msk] / wr[msk].sum()
        obs = float(((res.did.to_numpy() * s)[msk]) @ ww)
        nul = (draws[:, msk] * s[msk]) @ ww
        ri[nome] = {"obs": obs, "p_ri": float(np.mean(np.abs(nul) >= abs(obs))), "dp_nulo": float(nul.std())}
    R["aleatorizacao"] = ri
    # F4 placebo no tempo (evento 12 meses antes, unidade estavel no modo de partida)
    fake = e_main.copy(); fake["m"] = fake.m - 12
    keep = []
    for _, r in fake.iterrows():
        m = int(r.m)
        if m - W < 0: keep.append(False); continue
        n1, a1 = pn.soma("N", m - W, m)[int(r.u)], pn.soma("A", m - W, m)[int(r.u)]
        n2, a2 = pn.soma("N", m, m + W)[int(r.u)], pn.soma("A", m, m + W)[int(r.u)]
        if n1 == 0 or n2 == 0: keep.append(False); continue
        s1, s2 = a1 / n1, a2 / n2
        keep.append((s1 <= .1 and s2 <= .1) if r.tipo == "A->AF" else (s1 >= .9 and s2 >= .9))
    fake = fake[np.array(keep, bool)]
    rf = Mo.did_eventos(pn, fake, y="ln_lic", perfil=False, **base)
    R["F4_placebo_tempo_12m"] = X.agrega(rf, un) if len(rf) else {"n": 0}
    # placebo: ln do n de itens por compra
    r = Mo.did_eventos(pn, e_main, y="ln_it", perfil=False, **base)
    R["placebo_ln_itens"] = X.agrega(r, un, ic=False)
    # secundarios (Holm)
    sec = {}
    for y in ["s1", "s2", "med", "mx"]:
        r = Mo.did_eventos(pn, e_main, y=y, perfil=False, **base)
        sec[y] = X.agrega(r, un, ic=False) if len(r) else {"n": 0}
    ps = {y: v["efeito_AF"]["p_wild"] for y, v in sec.items() if "efeito_AF" in v}
    for y, p in X.holm(ps).items(): sec[y]["efeito_AF"]["p_holm"] = p
    R["secundarios"] = sec
    res.drop(columns=["w_prec"]).to_csv(AQ / "eventos_did_entrada.csv", index=False)
    R["tempo_s"] = round(time.time() - T0)
    (AQ / "resultados_p1.json").write_text(json.dumps(R, ensure_ascii=False, indent=1, default=float), encoding="utf-8")
    log("FIM")


if __name__ == "__main__":
    main()
