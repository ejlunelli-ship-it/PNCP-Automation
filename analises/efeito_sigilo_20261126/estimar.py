"""Estimação: orçamento sigiloso × aberto e resultado do pregão. Blocos A–K (ver protocolo.md).

Uso: python estimar.py [bloco ...]   (sem argumentos: todos; cada bloco grava resultados/<bloco>*.csv e pula se existir,
salvo com --refazer).
"""
import json
import os
import sys
import time

import numpy as np
import pandas as pd

sys_out = __import__("sys").stdout
if hasattr(sys_out, "reconfigure"):
    sys_out.reconfigure(encoding="utf-8")
from scipy import stats

from sig.inferencia import codificar, demean, holm, remover_singletons, vcov_cluster
from sig.modelos import FES, controles, iv_fe, logit_agregado, oster, preparar_amostra, quantis_boot, reg_fe

TRAB = os.environ.get("SIGILO_TRAB", "D:/efeito_sigilo_trabalho")
RES = os.environ.get("SIGILO_RES", os.path.join(os.path.dirname(os.path.abspath(__file__)), "resultados"))
os.makedirs(RES, exist_ok=True)
REFAZER = "--refazer" in sys.argv
LOG = open(f"{TRAB}/log_estimar.txt", "a", encoding="utf-8")
PRECO = ["D1", "D2", "D3", "D4", "D5", "V1"]
PROC = ["deserto", "fracassado", "homol"]
CAT = ["produto", "uasg", "cnpj", "ncp", "uf", "mes", "tri", "esfera", "modo", "classe"]


def log(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a)
    print(s, flush=True)
    LOG.write(s + "\n")
    LOG.flush()


TXT = {"cnpj", "uf", "tri", "esfera", "modo", "classe"}          # rótulos guardados como categoria (barato)
NAO_USAR = {"cod_fornecedor", "D1_pct_dummy"}


def carregar(nome, ms="M", manter_ncp_txt=False, extra_txt=()):
    """Lê com pyarrow e codificação de dicionário (strings nunca viram objetos Python); FE como int32."""
    import pyarrow as pa
    import pyarrow.parquet as pq
    arq = f"{TRAB}/{nome}.parquet"
    esquema = pq.ParquetFile(arq).schema_arrow
    cols = [c for c in esquema.names if c not in NAO_USAR]
    texto = [c for c in cols if pa.types.is_string(esquema.field(c).type) or pa.types.is_large_string(esquema.field(c).type)]
    tab = pq.read_table(arq, columns=cols, read_dictionary=texto)
    if ms:
        tab = tab.filter(pa.compute.equal(tab["ms"].cast(pa.string()), ms))
    d = tab.to_pandas(self_destruct=True, split_blocks=True)
    del tab
    pa.default_memory_pool().release_unused()
    for c in CAT:
        if c in d:
            if c in TXT or c in extra_txt or (c == "ncp" and manter_ncp_txt):
                d[c + "_txt"] = d[c].cat.remove_unused_categories() if hasattr(d[c], "cat") else d[c].astype("category")
            d[c] = (d[c].cat.codes if hasattr(d[c], "cat") else pd.factorize(d[c])[0]).astype(np.int32)
    for c in d.columns:
        if d[c].dtype == "float64" and c not in PRECO and c not in ("lnq", "ln_vte", "estimado", "homologado_valor", "lnp"):
            d[c] = d[c].astype("float32")
        elif d[c].dtype == "int64":
            d[c] = d[c].astype(np.int32)
    return d


def alinhar(p, dec, cols):
    """Recodifica `cols` de p e dec com o mesmo dicionário (o de p), via rótulos em texto. Necessário porque cada
    arquivo é lido com o seu próprio dicionário: códigos iguais em p e dec não significam a mesma UASG/compra."""
    for c in cols:
        cats = p[c + "_txt"].cat.categories
        p[c] = p[c + "_txt"].cat.codes.astype(np.int64)
        cod = pd.Categorical(dec[c + "_txt"].astype(str), categories=cats).codes.astype(np.int64)
        fora = cod < 0
        if fora.any():
            cod[fora] = len(cats) + pd.factorize(dec.loc[fora, c + "_txt"].astype(str))[0]
        dec[c] = cod
    return p, dec


def feito(nome):
    return os.path.exists(f"{RES}/{nome}.csv") and not REFAZER


def salvar(linhas, nome):
    df = pd.DataFrame(linhas)
    df.to_csv(f"{RES}/{nome}.csv", index=False)
    log("gravado", nome, len(df))
    return df


# ---------------------------------------------------------------- A: descritivas e balanço
def bloco_A(p, dec):
    if feito("A_descritivas"):
        return
    linhas = []
    for s in (0, 1):
        q = p[p.sigilo == s]
        r = {"sigilo": s, "itens_preco": len(q), "compras": q.ncp.nunique(), "cnpjs": q.cnpj.nunique(),
             "uasgs": q.uasg.nunique(), "produtos": q.produto.nunique()}
        for y in PRECO + ["D1_pct"]:
            v = q[y].dropna()
            r.update({f"{y}_n": len(v), f"{y}_media": v.mean(), f"{y}_mediana": v.median(), f"{y}_dp": v.std()})
        for c in ("af", "fa", "srp", "me_epp", "exclusiva", "lnq", "ln_vte"):
            r[f"media_{c}"] = q[c].mean()
        for e in ("F", "E", "M", "D"):
            r[f"esfera_{e}"] = (q.esfera_txt == e).mean()
        for a in sorted(p.ano.unique()):
            r[f"ano_{a}"] = (q.ano == a).mean()
        qd = dec[dec.sigilo == s]
        r.update({"itens_decididos": len(qd), "taxa_deserto": qd.deserto.mean(), "taxa_fracassado": qd.fracassado.mean(),
                  "taxa_homologado": qd.homol.mean()})
        linhas.append(r)
    salvar(linhas, "A_descritivas")
    # diferenças padronizadas
    bal = []
    for c in ("af", "fa", "srp", "me_epp", "exclusiva", "lnq", "ln_vte"):
        a, b = p.loc[p.sigilo == 1, c].dropna(), p.loc[p.sigilo == 0, c].dropna()
        bal.append({"variavel": c, "media_s1": a.mean(), "media_s0": b.mean(),
                    "dif_padronizada": (a.mean() - b.mean()) / np.sqrt((a.var() + b.var()) / 2)})
    salvar(bal, "A_balanco_bruto")
    # sigilo por ano, modo e esfera (uso)
    uso = dec.groupby(["ano", "modo_txt", "esfera_txt"]).sigilo.agg(["mean", "size"]).reset_index()
    uso.to_csv(f"{RES}/A_uso_sigilo.csv", index=False)
    # concentração: participação dos CNPJs nos sigilosos
    top = p[p.sigilo == 1].groupby("cnpj_txt").size().sort_values(ascending=False)
    (top / top.sum()).head(30).rename("share").to_csv(f"{RES}/A_top_cnpj_sigilo.csv")
    # mistura dentro da compra e da UASG
    mix = p.groupby("ncp").sigilo.agg(["min", "max"])
    mixu = p.groupby("uasg").sigilo.agg(["min", "max"])
    json.dump({"compras_mistas": int((mix["min"] != mix["max"]).sum()), "compras": int(len(mix)),
               "uasgs_mistas": int((mixu["min"] != mixu["max"]).sum()), "uasgs": int(len(mixu)),
               "itens_em_compras_mistas": int(p.ncp.isin(mix.index[mix["min"] != mix["max"]]).sum())},
              open(f"{RES}/A_mistura.json", "w"), indent=2)


# ---------------------------------------------------------------- B: testes brutos e distribuição
def bloco_B(p, dec):
    if feito("B_quantis_residuos"):
        return
    if not feito("B_testes_brutos"):
        _bloco_B_testes(p, dec)
    if not feito("B_quantis"):
        _bloco_B_quantis(p)
    _bloco_B_residuos(p)


def _bloco_B_testes(p, dec):
    linhas = []
    for y in PRECO + ["D1_pct"]:
        q = p[p[y].notna()]
        a, b = q.loc[q.sigilo == 1, y].to_numpy(), q.loc[q.sigilo == 0, y].to_numpy()
        w = stats.ttest_ind(a, b, equal_var=False)
        mw = stats.mannwhitneyu(a, b, alternative="two-sided", method="asymptotic")
        ks = stats.ks_2samp(a, b, method="asymp")
        rc = reg_fe(q, y, rotulo="bruto CR1")
        linhas.append({"y": y, "n_s1": len(a), "n_s0": len(b), "media_s1": a.mean(), "media_s0": b.mean(),
                       "dif": a.mean() - b.mean(), "welch_t": w.statistic, "welch_p": w.pvalue,
                       "ep_cr1_cnpj": rc["ep"], "p_cr1_cnpj": rc["p"], "mediana_s1": np.median(a), "mediana_s0": np.median(b),
                       "mw_U": mw.statistic, "mw_p": mw.pvalue, "prob_superioridade": mw.statistic / (len(a) * len(b)),
                       "ks_D": ks.statistic, "ks_p": ks.pvalue})
        log("B", y, linhas[-1]["dif"])
    for y in PROC:
        a, b = dec.loc[dec.sigilo == 1, y].to_numpy(), dec.loc[dec.sigilo == 0, y].to_numpy()
        rc = reg_fe(dec, y, rotulo="bruto CR1")
        z = stats.ttest_ind(a, b, equal_var=False)
        linhas.append({"y": y, "n_s1": len(a), "n_s0": len(b), "media_s1": a.mean(), "media_s0": b.mean(),
                       "dif": a.mean() - b.mean(), "welch_t": z.statistic, "welch_p": z.pvalue,
                       "ep_cr1_cnpj": rc["ep"], "p_cr1_cnpj": rc["p"]})
    salvar(linhas, "B_testes_brutos")


def _bloco_B_quantis(p):
    qs = []
    for y in ("D1", "D2", "D4"):
        q = p[p[y].notna()]
        r = quantis_boot(q[y], q.sigilo, q.cnpj, B=199)
        r.insert(0, "y", y)
        qs.append(r)
        log("B quantis", y)
    pd.concat(qs).to_csv(f"{RES}/B_quantis.csv", index=False)


def _bloco_B_residuos(p):
    # quantis dos resíduos de M3 (diferença distributiva condicional)
    qr = []
    for y in ("D1", "D2"):
        sub, codes = preparar_amostra(p, y, "sigilo", controles("M3", y, y != "D1"), [tuple_cols(f) for f in FES["M3"]])
        ctrl = controles("M3", y, y != "D1")
        M = np.column_stack([sub[y].to_numpy(float)] + [sub[c].to_numpy(float) for c in ctrl])
        D = demean(M, codes, None, 1e-7, 3000)
        yd, Z = D[:, 0], D[:, 1:]
        yr = yd - Z @ np.linalg.lstsq(Z, yd, rcond=None)[0]
        r = quantis_boot(yr, sub.sigilo, sub.cnpj, B=199)
        r.insert(0, "y", y + " residualizado M3 (sem sigilo)")
        qr.append(r)
    pd.concat(qr).to_csv(f"{RES}/B_quantis_residuos.csv", index=False)


def tuple_cols(f):
    return tuple(f)


# ---------------------------------------------------------------- C: escada de efeitos fixos
PRINCIPAIS = {("D1", "M3"), ("D2", "M3"), ("homol", "M3"), ("D1", "M4"), ("D2", "M4"), ("homol", "M4")}


def bloco_C(p, dec):
    nome = "C_escada"
    if feito(nome):
        return
    linhas = []
    for base, ys in ((p, PRECO), (dec, PROC)):
        for y in ys:
            for m, fes in FES.items():
                usar_vte = y not in ("D1", "D5", "V1")
                ctrl = controles(m, y, usar_vte)
                princ = (y, m) in PRINCIPAIS
                t = time.time()
                r = reg_fe(base, y, ctrl=ctrl, fes=fes, rotulo=m, wcr=999 if princ else 0,
                           cluster2="produto" if princ else None)
                r["modelo"] = m
                r["principal"] = princ
                r["segundos"] = time.time() - t
                linhas.append(r)
                log("C", y, m, round(r.get("beta", np.nan), 3), round(r.get("ep", np.nan), 3), r.get("obs"), round(r["segundos"]))
                pd.DataFrame(linhas).to_csv(f"{RES}/{nome}_parcial.csv", index=False)
    df = pd.DataFrame(linhas)
    pr = df.principal.fillna(False).astype(bool)
    df.loc[pr, "p_holm_familia"] = holm(df.loc[pr, "p"].to_numpy())
    df.loc[pr, "p_holm_wcr"] = holm(df.loc[pr, "p_wcr"].to_numpy())
    salvar(df, nome)


# ---------------------------------------------------------------- D: CEM
def bloco_D(p, dec):
    if feito("D_cem"):
        return
    linhas, bal = [], []
    q = p
    q["qq"] = q.groupby("produto").lnq.rank(pct=True).mul(5).clip(upper=4.999).fillna(-1).astype(int)
    q["cel"] = codificar(q.produto.to_numpy(), q.ano.to_numpy(), q.uf.to_numpy(), q.modo.to_numpy(), q.qq.to_numpy())
    for y in ("D1", "D2", "D4", "D5", "V1"):
        s = q[q[y].notna()].copy()
        g = s.groupby("cel").sigilo.agg(["sum", "size"])
        g["n0"] = g["size"] - g["sum"]
        ok = g.index[(g["sum"] > 0) & (g["n0"] > 0)]
        s = s[s.cel.isin(ok)].copy()
        n1 = s.groupby("cel").sigilo.transform("sum")
        n0 = s.groupby("cel").sigilo.transform("size") - n1
        N1, N0 = s.sigilo.sum(), (1 - s.sigilo).sum()
        s["w_cem"] = np.where(s.sigilo == 1, 1.0, (n1 / n0) * (N0 / N1))
        r = reg_fe(s, y, fes=[("cel",)], peso="w_cem", rotulo="CEM (ATT)")
        r.update({"celulas_com_ambos": len(ok), "s1_pareados": int(N1), "s1_total": int(q[q[y].notna()].sigilo.sum())})
        linhas.append(r)
        # ATT com controles de UASG (CEM + FE UASG)
        r2 = reg_fe(s, y, ctrl=["lnq", "me_epp", "exclusiva", "srp"], fes=[("cel",), ("uasg",)], peso="w_cem",
                    rotulo="CEM + FE UASG")
        linhas.append(r2)
        log("D", y, r["beta"], r2["beta"])
        if y == "D2":
            for c in ("lnq", "srp", "me_epp", "exclusiva", "ln_vte", "af"):
                ss = s[s[c].notna()]
                m1 = np.average(ss.loc[ss.sigilo == 1, c])
                m0 = np.average(ss.loc[ss.sigilo == 0, c], weights=ss.loc[ss.sigilo == 0, "w_cem"])
                sd = np.sqrt((ss.loc[ss.sigilo == 1, c].var() + ss.loc[ss.sigilo == 0, c].var()) / 2)
                bal.append({"variavel": c, "media_s1": m1, "media_s0_ponderada": m0, "dif_padronizada": (m1 - m0) / sd})
    salvar(linhas, "D_cem")
    salvar(bal, "D_cem_balanco")


# ---------------------------------------------------------------- E: IPW e duplamente robusto
def bloco_E(p, dec):
    if feito("E_ipw"):
        return
    q = p
    q["grupo2"] = q.classe_txt.astype(str).str[:2]
    q["lnq_dec"] = pd.qcut(q.lnq.rank(method="first"), 10, labels=False)
    q["vte_dec"] = pd.qcut(q.ln_vte.fillna(q.ln_vte.median()).rank(method="first"), 10, labels=False)
    covs = ["uf_txt", "ano", "modo_txt", "esfera_txt", "grupo2", "srp", "me_epp", "exclusiva", "lnq_dec", "vte_dec"]
    for c in covs:
        q[c] = pd.Categorical(q[c].astype(str))
    rng = np.random.default_rng(11)
    amostra = rng.choice(len(q), size=min(400_000, len(q)), replace=False)

    def dm(df):
        X = pd.get_dummies(df[covs], drop_first=True, dtype=np.float32)
        X.insert(0, "const", np.float32(1))
        return X.to_numpy(np.float64)

    Xa = dm(q.iloc[amostra])
    b = logit_agregado(Xa, q.sigilo.to_numpy(float)[amostra], np.ones(len(amostra)))
    del Xa
    ps = np.empty(len(q))
    for i in range(0, len(q), 300_000):
        ps[i:i + 300_000] = 1 / (1 + np.exp(-(dm(q.iloc[i:i + 300_000]) @ b)))
    q["ps"] = ps
    cel = q
    linhas = []
    sobre = {"ps_s1_media": q.loc[q.sigilo == 1, "ps"].mean(), "ps_s0_media": q.loc[q.sigilo == 0, "ps"].mean(),
             "fora_aparo": float(((q.ps < 0.02) | (q.ps > 0.98)).mean()), "amostra_ajuste": len(amostra), "parametros": len(b),
             "auc": float(stats.mannwhitneyu(q.ps[q.sigilo == 1], q.ps[q.sigilo == 0]).statistic / ((q.sigilo == 1).sum() * (q.sigilo == 0).sum()))}
    q = q[(q.ps >= 0.02) & (q.ps <= 0.98)].copy()
    q["w_ipw"] = np.where(q.sigilo == 1, 1.0, q.ps / (1 - q.ps))
    for y in ("D1", "D2", "D4", "D5", "V1"):
        s = q[q[y].notna()]
        r = reg_fe(s, y, peso="w_ipw", rotulo="IPW ATT (Hajek)")
        r2 = reg_fe(s, y, ctrl=["lnq", "srp", "me_epp", "exclusiva", "af", "fa"], fes=[("produto", "ano"), ("uf", "mes")],
                    peso="w_ipw", rotulo="DR: IPW + regressão (FE produto×ano, UF×mês)")
        r3 = reg_fe(s, y, ctrl=["lnq", "srp", "me_epp", "exclusiva", "af", "fa"],
                    fes=[("produto", "ano"), ("uf", "mes"), ("uasg",)], peso="w_ipw", rotulo="DR + FE UASG")
        linhas += [r, r2, r3]
        log("E", y, r["beta"], r2["beta"], r3["beta"])
    salvar(linhas, "E_ipw")
    json.dump({k: float(v) for k, v in sobre.items()}, open(f"{RES}/E_propensao.json", "w"), indent=2)


# ---------------------------------------------------------------- F: Oster
def bloco_F(p, dec):
    if feito("F_oster"):
        return
    linhas = []
    for y in ("D1", "D2", "D4"):
        usar_vte = y != "D1"
        for completo in ("M3", "M4"):
            ctrl = controles(completo, y, usar_vte)
            sub, _ = preparar_amostra(p, y, "sigilo", ctrl, FES[completo])
            rt = reg_fe(sub, y, ctrl=ctrl, fes=FES[completo])
            rc = reg_fe(sub, y, fes=FES["M1"])
            rb = reg_fe(sub, y)
            for nome_c, r_c in (("M1 (produto×ano)", rc), ("bruto", rb)):
                o = oster(r_c["beta"], r_c["r2"], rt["beta"], rt["r2"])
                o.update({"y": y, "modelo_completo": completo, "modelo_curto": nome_c, "obs": rt["obs"]})
                linhas.append(o)
                o2 = oster(r_c["beta"], r_c["r2"], rt["beta"], rt["r2"], rmax_fator=99)
                linhas.append({**o2, "y": y, "modelo_completo": completo, "modelo_curto": nome_c + " | Rmax=1",
                               "obs": rt["obs"]})
            log("F", y, completo)
    salvar(linhas, "F_oster")


# ---------------------------------------------------------------- G: IV pela política da UASG
def bloco_G(p, dec):
    if feito("G_iv"):
        return
    p, dec = alinhar(p, dec, ["ncp", "uasg"])
    g = dec.groupby(["uasg", "tri"]).sigilo.agg(["sum", "size"]).rename(columns={"sum": "s_ut", "size": "n_ut"})
    gc = dec.groupby(["uasg", "tri", "ncp"]).sigilo.agg(["sum", "size"]).rename(columns={"sum": "s_c", "size": "n_c"})
    z = gc.join(g, on=["uasg", "tri"]).reset_index()
    z = z[z.n_ut > z.n_c]
    z["z_loo"] = (z.s_ut - z.s_c) / (z.n_ut - z.n_c)
    q = p.merge(z[["ncp", "z_loo"]], on="ncp", how="left")
    linhas = []
    for y in ("D1", "D2", "D4"):
        usar_vte = y != "D1"
        ctrl = ["lnq", "me_epp", "exclusiva", "af", "fa", "srp"] + (["ln_vte"] if usar_vte else [])
        for fes, rot in (([("uasg", "produto"), ("produto", "tri")], "FE UASG×produto + produto×trimestre"),
                         ([("uasg",), ("produto", "ano"), ("uf", "mes")], "FE UASG + produto×ano + UF×mês")):
            r = iv_fe(q, y, "sigilo", "z_loo", ctrl=ctrl, fes=fes, rotulo="2SLS " + rot)
            linhas.append(r)
            rr = reg_fe(q[q.z_loo.notna()], y, x="z_loo", ctrl=ctrl, fes=fes, rotulo="forma reduzida " + rot)
            rr["y"] = y
            linhas.append(rr)
            ro = reg_fe(q[q.z_loo.notna()], y, ctrl=ctrl, fes=fes, rotulo="MQO mesma amostra " + rot)
            linhas.append(ro)
            log("G", y, rot, r["beta"], r["F_primeira_etapa"], ro["beta"])
    # desfecho de processo
    qd = dec.merge(z[["ncp", "z_loo"]], on="ncp", how="left")
    for y in PROC:
        r = iv_fe(qd, y, "sigilo", "z_loo", ctrl=["lnq", "me_epp", "exclusiva", "af", "fa", "srp", "ln_vte"],
                  fes=[("uasg", "produto"), ("produto", "tri")], rotulo="2SLS FE UASG×produto + produto×trimestre")
        linhas.append(r)
        log("G", y, r["beta"])
    salvar(linhas, "G_iv")


# ---------------------------------------------------------------- H: estudo de eventos (mudança de política na UASG)
def eventos_uasg(dec, baixo=0.10, alto=0.50, min_pre=2, min_pos=2, sentido="adocao"):
    s = dec.groupby(["uasg", "tri_txt"]).sigilo.mean().reset_index().sort_values(["uasg", "tri_txt"])
    tris = sorted(dec.tri_txt.astype(str).unique())
    idx = {t: i for i, t in enumerate(tris)}
    s["t"] = s.tri_txt.astype(str).map(idx).astype(int)
    ev, nunca = {}, []
    for u, gg in s.groupby("uasg"):
        v = gg.sigilo.to_numpy()
        t = gg.t.to_numpy()
        a, b = (v <= baixo, v >= alto) if sentido == "adocao" else (v >= alto, v <= baixo)
        if a.all():
            nunca.append(u)
            continue
        # primeiro t* tal que todos antes em a e todos depois em b
        for k in range(min_pre, len(v) - min_pos + 1):
            if a[:k].all() and b[k:].all():
                ev[u] = t[k]
                break
    return ev, set(nunca), tris


def bloco_H(p, dec):
    if feito("H_eventos"):
        return
    p, dec = alinhar(p, dec, ["uasg"])
    # memória: descarta já (in place) as colunas que H não usa; as pilhas copiam só o necessário
    dec.drop(columns=[c for c in dec.columns if c not in ("uasg", "tri_txt", "sigilo")], inplace=True)
    eventos = {s_: eventos_uasg(dec, sentido=s_) for s_ in ("adocao", "abandono")}
    dec.drop(columns=list(dec.columns), inplace=True)
    precisa = ["uasg", "tri_txt", "produto", "tri", "lnq", "cnpj", "cnpj_txt", "ano", "ncp", "uf", "sigilo", "D1", "D2", "D4"]
    p.drop(columns=[c for c in p.columns if c not in precisa], inplace=True)
    import gc
    gc.collect()
    linhas, coefs = [], []
    janela = 4
    for sentido in ("adocao", "abandono"):
        ev, nunca, tris = eventos[sentido]
        idx = {t: i for i, t in enumerate(tris)}
        q = p
        q["t"] = q.tri_txt.astype(str).map(idx).astype(int)
        pilhas = []
        for coorte in sorted(set(ev.values())):
            trat = [u for u, c in ev.items() if c == coorte]
            m = q.uasg.isin(trat + list(nunca)) & q.t.between(coorte - janela, coorte + janela)
            st = q.loc[m].copy()
            st["pilha"] = coorte
            st["tratada"] = st.uasg.isin(trat).astype(int)
            st["k"] = (st.t - coorte).clip(-janela, janela)
            pilhas.append(st)
        if not pilhas:
            continue
        S = pd.concat(pilhas, ignore_index=True)
        del pilhas
        S["pos"] = (S.k >= 0).astype(int)
        S["did"] = S.tratada * S.pos
        n_trat = S.loc[S.tratada == 1].groupby("pilha").uasg.nunique().sum()
        for y in ("D2", "D1", "D4"):
            fes = [("pilha", "uasg", "produto"), ("pilha", "produto", "tri")]
            r = reg_fe(S, y, x="did", ctrl=["lnq"], fes=fes, rotulo=f"DiD empilhado ({sentido})")
            r.update({"sentido": sentido, "uasgs_tratadas": int(n_trat), "uasgs_controle": len(nunca),
                      "itens_tratados_pos": int(((S.tratada == 1) & (S.pos == 1) & S[y].notna()).sum())})
            linhas.append(r)
            # efeito do sigilo do item na própria amostra (1º estágio da política)
            r1 = reg_fe(S, "sigilo", x="did", ctrl=["lnq"], fes=fes, rotulo=f"1º estágio: sigilo ~ DiD ({sentido})")
            r1["sentido"] = sentido
            linhas.append(r1)
            log("H", sentido, y, r["beta"], r.get("ep"), n_trat)
            # coeficientes de evento
            ks = [k for k in range(-janela, janela + 1) if k != -1]
            for k in ks:
                S[f"e{k}"] = ((S.tratada == 1) & (S.k == k)).astype(float)
            sub, codes = preparar_amostra(S, y, "tratada", ["lnq"] + [f"e{k}" for k in ks], fes)
            if len(sub) < 50 or sub.cnpj.nunique() < 3:
                S = S.drop(columns=[f"e{k}" for k in ks])
                continue
            M = np.column_stack([sub[y].to_numpy(float)] + [sub[f"e{k}"].to_numpy(float) for k in ks] + [sub.lnq.to_numpy(float)])
            D = demean(M, codes, None, 1e-7, 3000)
            yd, Xd = D[:, 0], D[:, 1:]
            b = np.linalg.lstsq(Xd, yd, rcond=None)[0]
            e = yd - Xd @ b
            cl = codificar(sub.cnpj.to_numpy())
            V, G = vcov_cluster(Xd, e, cl)
            se = np.sqrt(np.maximum(np.diag(V), 0))
            pre = [i for i, k in enumerate(ks) if k < -1]
            Vp = V[np.ix_(pre, pre)]
            wald = float(b[pre] @ np.linalg.pinv(Vp) @ b[pre])
            p_pre = float(stats.f.sf(wald / len(pre), len(pre), G - 1))
            for i, k in enumerate(ks):
                coefs.append({"sentido": sentido, "y": y, "k": k, "beta": b[i], "ep": se[i],
                              "ic_inf": b[i] - 1.96 * se[i], "ic_sup": b[i] + 1.96 * se[i], "p_pre_conjunto": p_pre,
                              "obs": len(sub), "clusters": G})
            S = S.drop(columns=[f"e{k}" for k in ks])
    salvar(linhas, "H_eventos")
    salvar(coefs, "H_eventos_coef")


# ---------------------------------------------------------------- I: heterogeneidade
def bloco_I(p, dec):
    if feito("I_heterogeneidade"):
        return
    q = p
    q["faixa_q"] = pd.qcut(q.lnq.rank(method="first"), 3, labels=["baixa", "media", "alta"]).astype(str)
    grupos = {"modo": "modo_txt", "esfera": "esfera_txt", "ano": "ano", "srp": "srp", "quantidade": "faixa_q",
              "beneficio_exclusivo": "exclusiva"}
    linhas = []
    for y in ("D1", "D2"):
        usar_vte = y != "D1"
        for gn, col in grupos.items():
            for val, sub in q.groupby(col):
                if sub.sigilo.sum() < 500 or (1 - sub.sigilo).sum() < 500:
                    continue
                ctrl = [c for c in controles("M3", y, usar_vte) if sub[c].nunique() > 1]
                r = reg_fe(sub, y, ctrl=ctrl, fes=FES["M3"], rotulo=f"M3 | {gn} = {val}")
                r.update({"grupo": gn, "valor": str(val)})
                linhas.append(r)
                log("I", y, gn, val, r["beta"])
        # interação binária: AF × sigilo e SRP × sigilo
        for col in ("af", "srp", "exclusiva"):
            q["sx"] = q.sigilo * q[col]
            ctrl = ["sigilo"] + [c for c in controles("M3", y, usar_vte)]
            r = reg_fe(q, y, x="sx", ctrl=ctrl, fes=FES["M3"], rotulo=f"interação sigilo × {col} (M3)")
            r.update({"grupo": "interacao", "valor": col})
            linhas.append(r)
    salvar(linhas, "I_heterogeneidade")


# ---------------------------------------------------------------- J: sensibilidades
def bloco_J(p, dec):
    if feito("J_sensibilidade"):
        return
    linhas = []
    top = p[p.sigilo == 1].cnpj.value_counts().index[0]
    pc = p.groupby("ncp").ncp.transform("size")
    p = p.assign(w_compra=1.0 / pc)
    for y in ("D1", "D2"):
        usar_vte = y != "D1"
        ctrl = controles("M3", y, usar_vte)
        lim = 100 * np.log(4)
        casos = [
            ("corte |ln| < ln 4", p[p[y].abs() < lim], {}),
            ("peso igual por compra", p, {"peso": "w_compra"}),
            ("sem o maior CNPJ sigiloso", p[p.cnpj != top], {}),
            ("só 2025–2026", p[p.ano >= 2025], {}),
            ("sem 2026", p[p.ano <= 2025], {}),
            ("só Aberto", p[p.af + p.fa == 0], {}),
            ("só Aberto-Fechado", p[p.af == 1], {}),
            ("produtos com ≥ 20 CNPJs doadores", p[p.cd_all >= 20], {}),
            ("cluster UASG", p, {"cluster": "uasg"}),
            ("cluster produto", p, {"cluster": "produto"}),
            ("cluster UF", p, {"cluster": "uf"}),
        ]
        for rot, sub, kw in casos:
            ct = [c for c in ctrl if sub[c].nunique() > 1]
            r = reg_fe(sub, y, ctrl=ct, fes=FES["M3"], rotulo=rot, **kw)
            linhas.append(r)
            log("J", y, rot, r["beta"])
        # winsorizado 1/99 por produto? usa global
        lo, hi = p[y].quantile([0.01, 0.99])
        r = reg_fe(p.assign(yw=p[y].clip(lo, hi)), "yw", ctrl=ctrl, fes=FES["M3"], rotulo="winsorizado 1/99")
        r["y"] = y
        linhas.append(r)
    salvar(linhas, "J_sensibilidade")


# ---------------------------------------------------------------- L: serviços
def bloco_L(p, dec):
    if feito("L_servicos"):
        return
    linhas = []
    ps = p
    if len(ps) == 0:
        return
    for y in ("D1", "D2"):
        for m in ("M1", "M3", "M4"):
            r = reg_fe(ps, y, ctrl=controles(m, y, y != "D1"), fes=FES[m], rotulo=f"serviços {m}")
            linhas.append(r)
            log("L serviços", y, m, r["beta"])
    salvar(linhas, "L_servicos")


# ---------------------------------------------------------------- K: desfechos dos PDFs (Aberto-Fechado)
def bloco_K(p, dec):
    if feito("K_pdf"):
        return
    pa = pd.read_parquet(f"{TRAB}/parser.parquet")
    pa = pa[pa.status_extracao == "OK"]
    for c in ("n_forn", "lance_aberto", "lance_fechado", "lance_aberto_val", "lance_fechado_val", "estimado_pdf"):
        pa[c] = pd.to_numeric(pa[c], errors="coerce")
    pa = pa.drop_duplicates(["ncp", "numero_item"])
    p = p.assign(ncp_chave=p.ncp_txt.astype(str))
    q = p.merge(pa, left_on=["ncp_chave", "numero_item"], right_on=["ncp", "numero_item"], how="inner", suffixes=("", "_pdf"))
    q = q[q.af == 1].copy()
    q["ln_forn"] = np.log(q.n_forn.where(q.n_forn > 0))
    apos = np.fmin(q.lance_aberto, q.lance_fechado)
    q["ganho_fechada"] = 100 * np.log(q.lance_aberto / apos).where((q.lance_aberto > 0) & (apos > 0))
    q["fechada_melhora"] = (q.lance_fechado < q.lance_aberto).astype(float).where(q.lance_aberto > 0)
    q["D_aberto"] = 100 * np.log(q.estimado / q.lance_aberto).where((q.lance_aberto > 0) & (q.estimado > 0))
    q.loc[q.D_aberto.abs() >= 100 * np.log(10), "D_aberto"] = np.nan
    linhas = [{"rotulo": "ligação", "itens_af_precos": int((p.af == 1).sum()), "itens_ligados_pdf_ok": len(q),
               "s1_ligados": int(q.sigilo.sum())}]
    dec_af = dec  # não usado
    for y in ("ln_forn", "ganho_fechada", "fechada_melhora", "D_aberto"):
        for m in ("M1", "M3", "M4"):
            ctrl = [c for c in controles(m, y, True) if c not in ("af", "fa")]
            r = reg_fe(q, y, ctrl=ctrl, fes=FES[m], rotulo=f"AF/PDF {m}")
            linhas.append(r)
            log("K", y, m, r.get("beta"))
    # ln fornecedores como mediador do desconto
    r = reg_fe(q, "D2", ctrl=[c for c in controles("M3", "D2", True) if c not in ("af", "fa")] + ["ln_forn"],
               fes=FES["M3"], rotulo="D2 M3 controlando ln fornecedores (mediação)")
    linhas.append(r)
    r = reg_fe(q[q.ln_forn.notna()], "D2", ctrl=[c for c in controles("M3", "D2", True) if c not in ("af", "fa")],
               fes=FES["M3"], rotulo="D2 M3 mesma amostra sem ln fornecedores")
    linhas.append(r)
    salvar(linhas, "K_pdf")


BLOCOS = {"A": bloco_A, "B": bloco_B, "C": bloco_C, "D": bloco_D, "E": bloco_E, "F": bloco_F, "G": bloco_G,
          "H": bloco_H, "I": bloco_I, "J": bloco_J, "K": bloco_K, "L": bloco_L}


PRECISA_DEC = {"A", "B", "C", "G", "H"}


def main():
    pedidos = [a for a in sys.argv[1:] if a in BLOCOS] or list(BLOCOS)
    log("início", pedidos)
    for b in pedidos:
        t = time.time()
        ext = {"G": ("ncp", "uasg"), "H": ("uasg",)}.get(b, ())
        p = carregar("precos", ms="S" if b == "L" else "M", manter_ncp_txt=(b == "K"), extra_txt=ext)
        dec = carregar("decididos", extra_txt=ext) if b in PRECISA_DEC else None
        log("carregado", len(p), None if dec is None else len(dec))
        BLOCOS[b](p, dec)
        del p, dec
        log("bloco", b, "ok", round(time.time() - t), "s")


if __name__ == "__main__":
    main()
