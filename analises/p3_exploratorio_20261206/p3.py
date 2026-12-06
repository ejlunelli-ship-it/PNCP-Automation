"""P3 (EXPLORATORIO; protocolo licitantes_cobertura_protocolo_20261205 §5): seleção por cobertura, IPW, cobertura pré/pós,
mediação (anual) e competição esperada pré-tratamento. Sem regra de decisão. Uso: python -I p3.py"""
import json, sys, time
from pathlib import Path
import numpy as np, pandas as pd
AQ = Path(__file__).resolve().parent
P1D, P2D = AQ.parent / "p1_entrada_20261206", AQ.parent / "p2_matching_20261206"
TDC = AQ.parent / "testes_desenho_causal_20261123"
sys.path.insert(0, str(P1D)); sys.path.insert(0, str(P2D)); sys.path.insert(0, str(TDC))
import p1 as P1, p2 as P2
import comum as C, motor as Mo, executar as X
T0 = time.time()
log = lambda *a: print(f"[{time.time() - T0:5.0f}s]", *a, flush=True)
R = {}


def logit(Xm, y, it=50):
    Xm = np.column_stack([np.ones(len(Xm)), Xm]); b = np.zeros(Xm.shape[1])
    for _ in range(it):
        p = 1 / (1 + np.exp(-Xm @ b)); W = p * (1 - p) + 1e-9
        step = np.linalg.solve(Xm.T @ (W[:, None] * Xm) + 1e-6 * np.eye(len(b)), Xm.T @ (y - p))
        b += step
        if np.abs(step).max() < 1e-8: break
    return 1 / (1 + np.exp(-Xm @ b))


def smd(x, g):
    a, b = x[g], x[~g]
    s = np.sqrt((np.nanvar(a) + np.nanvar(b)) / 2)
    return float((np.nanmean(a) - np.nanmean(b)) / s) if s > 0 else 0.0


def dummies(s, top=None):
    s = s.astype(str)
    if top: s = s.where(s.isin(s.value_counts().index[:top]), "outros")
    return pd.get_dummies(s, drop_first=True).astype(float)


# ---------------------------------------------------------------------------------------------- P2: itens
def covar_itens(z):
    f = pd.DataFrame({"logq": z.logq.to_numpy(), "srp": z.srp.to_numpy(float), "benef": (z.beneficio != 0).astype(float).to_numpy(),
                      "r_valido": (np.isfinite(z.r) & (z.r > 0)).astype(float).to_numpy(),
                      "federal": (z.esfera == z.esfera.min()).astype(float).to_numpy()}, index=z.index)
    return pd.concat([f, dummies(z.ano).set_axis(z.index), dummies(z.classe, 8).set_axis(z.index)], axis=1)


def fe_reg_ipw(z, y, iw, x=None):
    s, t, v = z.s.to_numpy(), z.modo.to_numpy(float), z[y].to_numpy(float)
    S = s.max() + 1
    WF = np.bincount(s, weights=iw * (t == 1), minlength=S); WA = np.bincount(s, weights=iw * (t == 0), minlength=S)
    w = np.where(t == 1, iw, iw * (WF / np.where(WA > 0, WA, 1))[s])
    W = np.bincount(s, weights=w, minlength=S)
    dm = lambda a: a - (np.bincount(s, weights=w * a, minlength=S) / np.where(W > 0, W, 1))[s]
    cols = [dm(t)] + ([dm(z[x].to_numpy(float))] if x else [])
    Xd = np.column_stack(cols); yd = dm(v)
    A = np.linalg.inv(Xd.T @ (w[:, None] * Xd)); b = A @ (Xd.T @ (w * yd)); e = yd - Xd @ b
    sc = (Xd * (w * e)[:, None]) @ A[:, 0]
    se, G = P2.ep_orgao(z, sc)
    return {"beta": float(b[0]), "ep": se, "G": G}


def bloco_p2(d):
    out = {}
    k0 = ["orgao", "produto", "ano"]; k1 = k0 + ["srp", "beneficio", "faixa_q"]
    for nome, keys in [("principal", k1), ("simples", k0)]:
        for sig in (0, 1):
            z0 = d[d.sigilo.eq(sig)]
            A = P2.suporte(z0, keys)                                   # amostra (a), todos os itens do matching
            cov = covar_itens(A); r = {}
            r["cobertura_por_modo"] = A.groupby("modo").ok.mean().round(4).to_dict()
            # A. seleção: diferenças padronizadas (com licitantes - sem) por modo
            r["smd"] = {}
            for modo in (0, 1):
                m = (A.modo == modo).to_numpy(); g = A.ok.to_numpy()
                r["smd"][str(modo)] = {c: round(smd(cov[c].to_numpy()[m], g[m]), 3) for c in cov.columns if cov[c].std() > 0 and c in ("logq", "srp", "benef", "r_valido", "federal")}
            # B. IPW por modo
            ph = np.full(len(A), np.nan)
            for modo in (0, 1):
                m = (A.modo == modo).to_numpy()
                ph[m] = logit(cov[m].to_numpy(), A.ok.to_numpy(float)[m])
            A["ph"] = ph; A["iw"] = 1 / np.clip(ph, 0.1, 1)
            Zc = A[A.ok].copy()
            Z = P2.suporte(Zc.drop(columns=["s"]), keys); Z = Z.assign(iw=Z.iw)
            r["b"] = P2.resumo(Z)
            r["b_ipw"] = fe_reg_ipw(Z, "logp", np.ones(len(Z)))        # confere com b
            r["b_ipw"] = fe_reg_ipw(Z, "logp", Z.iw.to_numpy())
            r["d_ipw"] = fe_reg_ipw(Z, "logp", Z.iw.to_numpy(), "lnlic")
            r["d"] = P2.resumo(Z, x="lnlic")
            r["ipw_peso_max"] = float(Z.iw.max()); r["ipw_peso_medio"] = float(Z.iw.mean())
            # D. mediação (ABS 2016, linear): total = b; direto controlado = d; primeiro estágio a; gamma
            a1, sca, _ = P2.fe_reg(Z, "lnlic")
            ase, _ = P2.ep_orgao(Z, sca)
            r["mediacao"] = {"total_b": r["b"]["beta"], "direto_controlado_d": r["d"]["beta"], "primeiro_estagio_a_lnlic": a1,
                             "primeiro_estagio_ep": ase, "gamma_lnlic": r["d"]["gamma"],
                             "mediado_b_menos_d": r["b"]["beta"] - r["d"]["beta"], "produto_a_gamma": a1 * r["d"]["gamma"],
                             "pct_mediado": float(100 * (r["b"]["beta"] - r["d"]["beta"]) / r["b"]["beta"]) if r["b"]["beta"] else None}
            # E. história: itens OK com >=1 item OK anterior do mesmo produto no mesmo órgão (na amostra comum)
            Zh = Z.sort_values("abertura")
            prev = Zh.groupby(["orgao", "produto"]).cumcount() > 0
            r["historia_pre_na_amostra"] = {str(k): round(float(v), 3) for k, v in prev.groupby(Zh.modo).mean().items()}
            out[f"{nome}_s{sig}"] = r
            log(nome, sig, "b", round(r["b"]["beta"], 4), "b_ipw", round(r["b_ipw"]["beta"], 4), "d", round(r["d"]["beta"], 4),
                "med", {k: round(v, 4) for k, v in r["mediacao"].items() if k in ("primeiro_estagio_a_lnlic", "gamma_lnlic", "pct_mediado")})
    return out


# ---------------------------------------------------------------------------------------------- P1: compras
def bloco_p1():
    pn, un, ev, e_main = P1.paineis()
    cp = pd.read_pickle(P1D / "compras_lic.pkl")
    base_c = pd.read_pickle(C.DADOS / "compras.pkl")[["compra", "srp", "sig", "med", "excl", "n_itens", "regiao"]].rename(columns={"med": "medic"})
    cp = cp.merge(base_c, on="compra", how="left")
    cp["cob"] = cp.n_ok.notna()
    out = {"compras": len(cp), "cobertura_por_modo": cp.groupby("af").cob.mean().round(4).to_dict()}
    cov = pd.DataFrame({"ln_itens": np.log1p(cp.n_itens.fillna(0)), "srp": cp.srp.fillna(0), "sig": cp.sig.fillna(0), "medic": cp.medic.fillna(0),
                        "excl": cp.excl.fillna(0), "federal": (cp.esfera == "F").astype(float), "ano": cp.m // 12}, index=cp.index)
    out["smd"] = {str(af): {c: round(smd(cov[c].to_numpy()[(cp.af == af).to_numpy()], cp.cob.to_numpy()[(cp.af == af).to_numpy()]), 3)
                            for c in ["ln_itens", "srp", "sig", "medic", "excl", "federal"]} for af in (0, 1)}
    Xc = pd.concat([cov.drop(columns="ano"), dummies(cp.regiao.fillna("?")).set_axis(cp.index), dummies(cov.ano).set_axis(cp.index)], axis=1)
    ph = np.zeros(len(cp))
    for af in (0, 1):
        m = (cp.af == af).to_numpy(); ph[m] = logit(Xc[m].to_numpy(), cp.cob.to_numpy(float)[m])
    cp["w"] = 1 / np.clip(ph, 0.1, 1)
    # paineis: (i) IPW (pesos normalizados a média 1 nas cobertas), (ii) cobertura
    U, M = pn.U, pn.M
    z = cp[cp.cob]; wn = z.w / z.w.mean()
    S, Cw = np.zeros((U, M)), np.zeros((U, M))
    np.add.at(S, (z.u.to_numpy(), z.m.to_numpy()), (wn * z.ln_lic).to_numpy()); np.add.at(Cw, (z.u.to_numpy(), z.m.to_numpy()), wn.to_numpy())
    pn.P["S_lw"], pn.P["C_lw"] = S, Cw
    S2, C2 = np.zeros((U, M)), np.zeros((U, M))
    np.add.at(S2, (cp.u.to_numpy(), cp.m.to_numpy()), cp.cob.to_numpy(float)); np.add.at(C2, (cp.u.to_numpy(), cp.m.to_numpy()), 1.0)
    pn.P["S_cov"], pn.P["C_cov"] = S2, C2
    g, mde, var = P1.gate_pesos_mde(pn, un, ev, e_main)
    X.VAR = var
    base = dict(W=P1.W, cmin=P1.CMIN, unid=un, ev_todos=ev)
    res0, ctrl0 = Mo.did_eventos(pn, e_main, y="ln_lic", guardar_controles=True, **base)
    ks = set(res0.k)
    # (i) IPW
    r1 = Mo.did_eventos(pn, e_main, y="lw", perfil=False, **base); r1["cnpj"] = X.cl(r1, un)
    r0 = res0.copy(); r0["cnpj"] = X.cl(r0, un)
    def ag(r, **k):
        a = X.agrega(r, un, ic=False, **k); return {kk: (v if not isinstance(v, dict) else {x: v[x] for x in ("est", "ep", "p_wild") if x in v}) for kk, v in a.items() if kk in ("n", "efeito_AF", "A->AF", "AF->A")}
    out["principal_sem_ipw"] = ag(r0); out["principal_ipw"] = ag(r1)
    kk = set(r0.k) & set(r1.k)                      # mesma amostra de eventos nas duas versões
    out["mesma_amostra_eventos"] = {"n": len(kk), "sem_ipw": ag(r0[r0.k.isin(kk)]), "ipw": ag(r1[r1.k.isin(kk)])}
    # (ii) cobertura: DiD do indicador de compra coberta, nos mesmos eventos
    rc = Mo.did_eventos(pn, e_main, y="cov", perfil=False, **base); rc = rc[rc.k.isin(ks)]; rc["cnpj"] = X.cl(rc, un)
    out["cobertura_did"] = ag(rc, modo="iguais")
    # cota de sensibilidade (NÃO são limites de Lee): |viés| <= |Δcob|/cob × amplitude P5-P95 do ln_lic por compra
    q = cp[cp.cob].ln_lic.quantile([.05, .95]); amp = float(q.iloc[1] - q.iloc[0])
    dcov = abs(out["cobertura_did"]["efeito_AF"]["est"]); cobm = float(cp.cob.mean())
    out["cota_sensibilidade_cobertura"] = {"delta_cobertura_agregado": dcov, "cobertura_media": cobm, "amplitude_p5_p95_lnlic": amp,
                                           "vies_max_aprox_lp": float(dcov / cobm * amp),
                                           "nota": "aproximação conservadora e informal; limites de Lee em DiD de eventos não foram implementados"}
    # E. competição esperada pré-tratamento: média de ln_lic da unidade tratada na meia janela pré
    with np.errstate(invalid="ignore", divide="ignore"):
        r0["comp_pre"] = [pn.soma("S_ln_lic", m - 6, m)[u] / pn.soma("C_ln_lic", m - 6, m)[u] for u, m in zip(r0.u, r0.m)]
    med = float(np.nanmedian(r0.comp_pre))
    het = {"mediana_comp_pre_lnlic": med}
    for nome, msk in [("competicao_esperada_baixa", r0.comp_pre <= med), ("competicao_esperada_alta", r0.comp_pre > med)]:
        het[nome] = ag(r0[msk])
    r0["alta"] = (r0.comp_pre > med).astype(float)
    zz = r0.dropna(subset=["comp_pre"]); Xh = np.column_stack([np.ones(len(zz)), zz.alta])
    het["diferenca_alta_menos_baixa"] = C.resumo_lin(Xh, (zz.sinal * zz.did).to_numpy(), X.cl(zz, un), [0.0, 1.0],
                                                     X.pesos(zz, "precisao"), P1.B if hasattr(P1, "B") else 9999, ic=False)
    out["heterogeneidade_comp_pre"] = het
    return out


def main():
    R["P2_itens"] = bloco_p2(P2.carregar())
    log("P2 ok")
    R["P1_compras"] = bloco_p1()
    (AQ / "resultados_p3.json").write_text(json.dumps(R, ensure_ascii=False, indent=1, default=float), encoding="utf-8")
    log("FIM")


if __name__ == "__main__":
    main()
