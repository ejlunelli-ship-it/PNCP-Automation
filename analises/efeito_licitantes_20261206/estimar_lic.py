"""Estimação: número de licitantes × resultado do pregão (protocolo.md). Blocos A, B, C, D, E, F, I, K.
Uso: python -I estimar_lic.py [bloco ...] [--refazer]  (sem argumentos: todos). Saídas em resultados/."""
import json, os, sys, time
import numpy as np, pandas as pd
from scipy import stats
sys.stdout.reconfigure(encoding="utf-8")
SIG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "efeito_sigilo_20261126")
sys.path.insert(0, SIG)
from sig.inferencia import codificar, demean, holm
from sig.modelos import FES, CTRL_ITEM, CTRL_COMPRA, oster, preparar_amostra, quantis_boot, reg_fe, logit_agregado

TRAB = "D:/efeito_licitantes_trabalho"
RES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "resultados")
REFAZER = "--refazer" in sys.argv
LOG = open(f"{TRAB}/log_estimar.txt", "a", encoding="utf-8")
PRECO = ["D1", "D2", "D3", "D5", "V1"]
CAT = ["produto", "uasg", "cnpj", "ncp", "uf", "mes", "tri", "esfera", "modo", "classe"]
TXT = {"cnpj", "uf", "tri", "esfera", "modo", "classe"}
X = "ln_lic"


def log(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a); print(s, flush=True); LOG.write(s + "\n"); LOG.flush()


def controles(m, y, usar_vte=True):
    if m == "M1": return []
    c = list(CTRL_ITEM) + ["sigilo"]
    if m != "M5": c += [x for x in CTRL_COMPRA if usar_vte or x != "ln_vte"]
    return c


def carregar():
    import pyarrow as pa, pyarrow.parquet as pq
    arq = f"{TRAB}/precos_lic.parquet"
    esq = pq.ParquetFile(arq).schema_arrow
    cols = [c for c in esq.names if c not in ("cod_fornecedor", "D1_pct", "nd_all", "cd_all")]
    texto = [c for c in cols if pa.types.is_string(esq.field(c).type) or pa.types.is_large_string(esq.field(c).type)]
    tab = pq.read_table(arq, columns=cols, read_dictionary=texto)
    tab = tab.filter(pa.compute.equal(tab["ms"].cast(pa.string()), "M"))
    d = tab.to_pandas(self_destruct=True, split_blocks=True); del tab
    for c in CAT:
        if c in d:
            if c in TXT: d[c + "_txt"] = d[c].cat.remove_unused_categories() if hasattr(d[c], "cat") else d[c].astype("category")
            d[c] = (d[c].cat.codes if hasattr(d[c], "cat") else pd.factorize(d[c])[0]).astype(np.int32)
    for c in d.columns:
        if d[c].dtype == "float64" and c not in PRECO + ["lnq", "ln_vte", "estimado", "homologado_valor", "lnp", "ln_lic", "lic"]:
            d[c] = d[c].astype("float32")
        elif d[c].dtype == "int64": d[c] = d[c].astype(np.int32)
    return d


def feito(n): return os.path.exists(f"{RES}/{n}.csv") and not REFAZER
def salvar(linhas, n):
    df = pd.DataFrame(linhas); df.to_csv(f"{RES}/{n}.csv", index=False); log("gravado", n, len(df)); return df


def bloco_A(p):
    if feito("A_descritivas"): return
    L = []
    for nome, q in [("todos", p)] + [(f"modo_banco={m}", p[p.modo_banco == m]) for m in ("A", "AF")] + [(f"faixa={f}", p[p.faixa_lic == f]) for f in ("1", "2", "3-5", "6-10", ">10")]:
        r = {"grupo": nome, "itens": len(q), "compras": q.ncp.nunique(), "cnpjs": q.cnpj.nunique(), "uasgs": q.uasg.nunique(), "produtos": q.produto.nunique(),
             "lic_media": q.lic.mean(), "lic_mediana": q.lic.median()}
        for y in PRECO:
            v = q[y].dropna(); r.update({f"{y}_n": len(v), f"{y}_media": v.mean(), f"{y}_mediana": v.median()})
        for c in ("af", "srp", "sigilo", "me_epp", "exclusiva", "lnq", "ln_vte"): r[f"media_{c}"] = q[c].mean()
        L.append(r)
    salvar(L, "A_descritivas")
    bal = []
    for c in ("af", "fa", "srp", "sigilo", "me_epp", "exclusiva", "lnq", "ln_vte"):
        a, b = p.loc[p.alta == 1, c].dropna(), p.loc[p.alta == 0, c].dropna()
        bal.append({"variavel": c, "media_alta": a.mean(), "media_baixa": b.mean(), "dif_padronizada": (a.mean() - b.mean()) / np.sqrt((a.var() + b.var()) / 2)})
    salvar(bal, "A_balanco_bruto")
    json.dump({"corr_lic_D2": float(p[["ln_lic", "D2"]].dropna().corr().iloc[0, 1]), "corr_lic_D1": float(p[["ln_lic", "D1"]].dropna().corr().iloc[0, 1]),
               "corr_lic_V1": float(p[["ln_lic", "V1"]].dropna().corr().iloc[0, 1])}, open(f"{RES}/A_correlacoes.json", "w"), indent=1)


def bloco_B(p):
    if feito("B_testes_brutos"): return
    L = []
    for y in PRECO:
        q = p[p[y].notna()]
        a, b = q.loc[q.alta == 1, y].to_numpy(), q.loc[q.alta == 0, y].to_numpy()
        w = stats.ttest_ind(a, b, equal_var=False); mw = stats.mannwhitneyu(a, b, alternative="two-sided", method="asymptotic")
        rc = reg_fe(q, y, x="alta", rotulo="bruto CR1 alta"); rl = reg_fe(q, y, x=X, rotulo="bruto CR1 ln_lic")
        L.append({"y": y, "n_alta": len(a), "n_baixa": len(b), "media_alta": a.mean(), "media_baixa": b.mean(), "dif": a.mean() - b.mean(),
                  "welch_p": w.pvalue, "mw_p": mw.pvalue, "prob_superioridade": mw.statistic / (len(a) * len(b)),
                  "beta_alta_cr1": rc["beta"], "ep_alta_cr1": rc["ep"], "beta_lnlic_cr1": rl["beta"], "ep_lnlic_cr1": rl["ep"], "p_lnlic_cr1": rl["p"]})
        log("B", y, L[-1]["dif"], rl["beta"])
    salvar(L, "B_testes_brutos")
    qs = []
    for y in ("D1", "D2"):
        q = p[p[y].notna()]; r = quantis_boot(q[y], q.alta, q.cnpj, B=199); r.insert(0, "y", y); qs.append(r)
    pd.concat(qs).to_csv(f"{RES}/B_quantis.csv", index=False)
    pf = p[p.D2.notna()].groupby("faixa_lic").D2.agg(["mean", "median", "size"]).reset_index(); pf.to_csv(f"{RES}/B_D2_por_faixa.csv", index=False)


PRINC = {("D1", "M3"), ("D2", "M3"), ("D1", "M4"), ("D2", "M4")}


def bloco_C(p):
    n = "C_escada"
    if feito(n): return
    L = []
    for y in PRECO:
        for m, fes in FES.items():
            ctrl = controles(m, y, y not in ("D1", "D5", "V1")); princ = (y, m) in PRINC; t = time.time()
            r = reg_fe(p, y, x=X, ctrl=ctrl, fes=fes, rotulo=m, wcr=999 if princ else 0, cluster2="produto" if princ else None)
            r["modelo"] = m; r["principal"] = princ; r["segundos"] = time.time() - t; L.append(r)
            log("C", y, m, round(r.get("beta", np.nan), 3), round(r.get("ep", np.nan), 3), r.get("obs"), round(r["segundos"]))
            pd.DataFrame(L).to_csv(f"{RES}/{n}_parcial.csv", index=False)
    df = pd.DataFrame(L); pr = df.principal.fillna(False).astype(bool)
    df.loc[pr, "p_holm_familia"] = holm(df.loc[pr, "p"].to_numpy()); df.loc[pr, "p_holm_wcr"] = holm(df.loc[pr, "p_wcr"].to_numpy())
    salvar(df, n)


def bloco_D(p):
    if feito("D_cem"): return
    L, bal = [], []
    q = p
    q["qq"] = q.groupby("produto").lnq.rank(pct=True).mul(5).clip(upper=4.999).fillna(-1).astype(int)
    q["cel"] = codificar(q.produto.to_numpy(), q.ano.to_numpy(), q.uf.to_numpy(), q.modo.to_numpy(), q.qq.to_numpy())
    for y in ("D1", "D2", "D5", "V1"):
        s = q[q[y].notna()].copy(); g = s.groupby("cel").alta.agg(["sum", "size"]); g["n0"] = g["size"] - g["sum"]
        ok = g.index[(g["sum"] > 0) & (g["n0"] > 0)]; s = s[s.cel.isin(ok)].copy()
        n1 = s.groupby("cel").alta.transform("sum"); n0 = s.groupby("cel").alta.transform("size") - n1
        N1, N0 = s.alta.sum(), (1 - s.alta).sum(); s["w_cem"] = np.where(s.alta == 1, 1.0, (n1 / n0) * (N0 / N1))
        r = reg_fe(s, y, x="alta", fes=[("cel",)], peso="w_cem", rotulo="CEM (ATT)"); r.update({"celulas_com_ambos": len(ok), "alta_pareados": int(N1), "alta_total": int(q[q[y].notna()].alta.sum())})
        r2 = reg_fe(s, y, x="alta", ctrl=["lnq", "me_epp", "exclusiva", "srp", "sigilo"], fes=[("cel",), ("uasg",)], peso="w_cem", rotulo="CEM + FE UASG")
        L += [r, r2]; log("D", y, r["beta"], r2["beta"])
        if y == "D2":
            for c in ("lnq", "srp", "sigilo", "me_epp", "exclusiva", "ln_vte", "af"):
                ss = s[s[c].notna()]; m1 = np.average(ss.loc[ss.alta == 1, c]); m0 = np.average(ss.loc[ss.alta == 0, c], weights=ss.loc[ss.alta == 0, "w_cem"])
                sd = np.sqrt((ss.loc[ss.alta == 1, c].var() + ss.loc[ss.alta == 0, c].var()) / 2)
                bal.append({"variavel": c, "media_alta": m1, "media_baixa_ponderada": m0, "dif_padronizada": (m1 - m0) / sd})
    salvar(L, "D_cem"); salvar(bal, "D_cem_balanco")


def bloco_E(p):
    if feito("E_ipw"): return
    q = p
    q["grupo2"] = q.classe_txt.astype(str).str[:2]
    q["lnq_dec"] = pd.qcut(q.lnq.rank(method="first"), 10, labels=False)
    q["vte_dec"] = pd.qcut(q.ln_vte.fillna(q.ln_vte.median()).rank(method="first"), 10, labels=False)
    covs = ["uf_txt", "ano", "modo_txt", "esfera_txt", "grupo2", "srp", "sigilo", "me_epp", "exclusiva", "lnq_dec", "vte_dec"]
    for c in covs: q[c] = pd.Categorical(q[c].astype(str))
    rng = np.random.default_rng(11); amostra = rng.choice(len(q), size=min(400_000, len(q)), replace=False)

    def dm(df):
        Xm = pd.get_dummies(df[covs], drop_first=True, dtype=np.float32); Xm.insert(0, "const", np.float32(1)); return Xm.to_numpy(np.float64)
    b = logit_agregado(dm(q.iloc[amostra]), q.alta.to_numpy(float)[amostra], np.ones(len(amostra)))
    ps = np.empty(len(q))
    for i in range(0, len(q), 300_000): ps[i:i + 300_000] = 1 / (1 + np.exp(-(dm(q.iloc[i:i + 300_000]) @ b)))
    q["ps"] = ps
    sobre = {"ps_alta_media": q.loc[q.alta == 1, "ps"].mean(), "ps_baixa_media": q.loc[q.alta == 0, "ps"].mean(), "fora_aparo": float(((q.ps < .02) | (q.ps > .98)).mean()),
             "auc": float(stats.mannwhitneyu(q.ps[q.alta == 1], q.ps[q.alta == 0]).statistic / ((q.alta == 1).sum() * (q.alta == 0).sum()))}
    q = q[(q.ps >= .02) & (q.ps <= .98)].copy(); q["w_ipw"] = np.where(q.alta == 1, 1.0, q.ps / (1 - q.ps))
    L = []
    for y in ("D1", "D2", "D5", "V1"):
        s = q[q[y].notna()]
        r = reg_fe(s, y, x="alta", peso="w_ipw", rotulo="IPW ATT (Hajek)")
        r2 = reg_fe(s, y, x="alta", ctrl=["lnq", "srp", "me_epp", "exclusiva", "af", "fa", "sigilo"], fes=[("produto", "ano"), ("uf", "mes")], peso="w_ipw", rotulo="DR: IPW + FE produto×ano, UF×mês")
        r3 = reg_fe(s, y, x="alta", ctrl=["lnq", "srp", "me_epp", "exclusiva", "af", "fa", "sigilo"], fes=[("produto", "ano"), ("uf", "mes"), ("uasg",)], peso="w_ipw", rotulo="DR + FE UASG")
        L += [r, r2, r3]; log("E", y, r["beta"], r2["beta"], r3["beta"])
    salvar(L, "E_ipw"); json.dump({k: float(v) for k, v in sobre.items()}, open(f"{RES}/E_propensao.json", "w"), indent=2)


def bloco_F(p):
    if feito("F_oster"): return
    L = []
    for y in ("D1", "D2"):
        for completo in ("M3", "M4"):
            ctrl = controles(completo, y, y != "D1"); sub, _ = preparar_amostra(p, y, X, ctrl, FES[completo])
            rt = reg_fe(sub, y, x=X, ctrl=ctrl, fes=FES[completo]); rc = reg_fe(sub, y, x=X, fes=FES["M1"]); rb = reg_fe(sub, y, x=X)
            for nc, r_c in (("M1 (produto×ano)", rc), ("bruto", rb)):
                o = oster(r_c["beta"], r_c["r2"], rt["beta"], rt["r2"]); o.update({"y": y, "modelo_completo": completo, "modelo_curto": nc, "obs": rt["obs"]}); L.append(o)
                o2 = oster(r_c["beta"], r_c["r2"], rt["beta"], rt["r2"], rmax_fator=99); L.append({**o2, "y": y, "modelo_completo": completo, "modelo_curto": nc + " | Rmax=1", "obs": rt["obs"]})
            log("F", y, completo)
    salvar(L, "F_oster")


def bloco_I(p):
    if feito("I_heterogeneidade"): return
    L = []
    p["q_terc"] = p.groupby("produto").lnq.rank(pct=True).mul(3).clip(upper=2.999).fillna(-1).astype(int)
    for rot, col in (("modo_banco", "modo_banco"), ("esfera", "esfera_txt"), ("ano", "ano"), ("quantidade (tercil)", "q_terc"), ("sigilo", "sigilo"), ("srp", "srp")):
        for v in sorted(p[col].astype(str).unique()):
            s = p[p[col].astype(str) == v]
            for y in ("D1", "D2"):
                r = reg_fe(s, y, x=X, ctrl=controles("M3", y, y != "D1"), fes=FES["M3"], rotulo=f"M3 | {rot}={v}"); r.update({"grupo": rot, "valor": v}); L.append(r)
            log("I", rot, v)
    salvar(L, "I_heterogeneidade")


def bloco_K(p=None):
    """P5 adaptado: ganho da etapa fechada (só AF) × licitantes. ganho = 100·ln(melhor lance aberto / melhor lance fechado) (> 0: a fechada melhora)."""
    if feito("K_ganho_fechada"): return
    cols = ["ncp", "numero_item", "modo_banco", "ms", "uasg", "cnpj", "produto", "ano", "mes", "uf", "lnq", "ln_vte", "me_epp", "exclusiva", "srp",
            "sigilo", "af", "fa", "ln_lic", "lic", "alta", "modo"]
    d = pd.read_parquet(f"{TRAB}/precos_lic.parquet", columns=cols)
    d = d[(d.modo_banco == "AF") & (d.ms == "M") & (d.modo == "Aberto-Fechado")].copy()
    par = pd.read_parquet("D:/efeito_sigilo_trabalho/parser.parquet", columns=["ncp", "numero_item", "lance_aberto", "lance_fechado"])
    par = par[(par.lance_aberto > 0) & (par.lance_fechado > 0)].copy()
    par["ganho"] = 100 * np.log(par.lance_aberto / par.lance_fechado)
    lim = 100 * np.log(10)
    n_ant = len(par); par = par[par.ganho.abs() < lim]
    par["numero_item"] = par.numero_item.astype(float)
    d = d.merge(par[["ncp", "numero_item", "ganho"]], on=["ncp", "numero_item"], how="inner")
    log("K: itens AF com licitantes e ganho:", len(d), "ganho médio", round(d.ganho.mean(), 2), "% (1-fechada/aberta)", round(100 * (1 - np.exp(-d.ganho / 100)).mean(), 2))
    for c in ("produto", "uasg", "cnpj", "ncp", "uf", "mes"): d[c] = pd.factorize(d[c])[0].astype(np.int32)
    L = []
    for x in ("ln_lic", "alta"):
        for m, fes in FES.items():
            ctrl = controles(m, "ganho", True)
            r = reg_fe(d, "ganho", x=x, ctrl=[c for c in ctrl if c not in ("af", "fa")], fes=fes, rotulo=m, wcr=0); r["modelo"] = m; L.append(r)
            log("K", x, m, round(r.get("beta", np.nan), 3), round(r.get("ep", np.nan), 3), r.get("obs"))
    salvar(L, "K_ganho_fechada")
    d["faixa"] = pd.cut(d.lic, [0, 1, 2, 5, 10, 10 ** 9], labels=["1", "2", "3-5", "6-10", ">10"])
    d.groupby("faixa", observed=True).ganho.agg(["mean", "median", "size"]).reset_index().to_csv(f"{RES}/K_ganho_por_faixa.csv", index=False)
    json.dump({"itens": len(d), "descartados_corte_plausibilidade": n_ant - len(par) if False else None}, open(f"{RES}/K_meta.json", "w"))


BLOCOS = {"A": bloco_A, "B": bloco_B, "C": bloco_C, "D": bloco_D, "E": bloco_E, "F": bloco_F, "I": bloco_I, "K": bloco_K}


def main():
    pedidos = [a for a in sys.argv[1:] if a in BLOCOS] or list(BLOCOS)
    p = None
    for b in pedidos:
        if b != "K" and p is None:
            t = time.time(); p = carregar(); log("carregado", len(p), "itens (materiais)", round(time.time() - t), "s")
        t = time.time(); BLOCOS[b](p); log("bloco", b, "ok", round(time.time() - t), "s")
    log("FIM")


if __name__ == "__main__":
    main()
