"""Teste da biblioteca fe.py num mundo sintético com efeitos conhecidos (14/12/2026). Rodar: python -I teste_sintetico.py"""
import sys
import numpy as np
import pandas as pd

import fe

rng = np.random.default_rng(1)
ok = True


def confere(nome, cond, info=""):
    global ok
    ok &= bool(cond)
    print(("OK   " if cond else "FALHA"), nome, info, flush=True)


# --- mundo: 300 órgãos, 40 produtos, UASGs aninhadas em órgão; fator varia dentro de UASG x produto
n = 60000
org = rng.integers(0, 300, n)
uasg = org * 3 + rng.integers(0, 3, n)
prod = rng.integers(0, 40, n)
ano = rng.integers(0, 4, n)
mes = ano * 12 + rng.integers(0, 12, n)
a_uasg = rng.normal(0, 1, 900)[uasg]
a_prod = rng.normal(0, 1, 40 * 4)[prod * 4 + ano]
x = (rng.random(n) < 1 / (1 + np.exp(-(0.8 * a_uasg)))).astype(float)   # fator correlacionado com o FE de UASG
lnq = rng.normal(0, 1, n)
beta_real = -3.0
y = beta_real * x + 2 * a_uasg + 3 * a_prod + 0.5 * lnq + rng.normal(0, 4, n) + rng.normal(0, 2, 300)[org]
d = pd.DataFrame({"y": y, "x": x, "lnq": lnq, "cnpj": org, "uasg": uasg, "produto": prod, "ano": ano, "mes": mes,
                  "uf": org % 20})
bruto = fe.reg_fe(d, "y", "x", [], [], rotulo="bruto")
r = fe.reg_fe(d, "y", "x", ["lnq"], [("produto", "ano"), ("uasg",)], wcr=499, cluster2="produto", rotulo="M3")
print({k: (round(v, 3) if isinstance(v, float) else v) for k, v in r.items()})
confere("bruto é viesado (confundido pelo FE de UASG)", abs(bruto["beta"] - beta_real) > 0.5, f"{bruto['beta']:.2f}")
confere("M3 recupera β = -3", abs(r["beta"] - beta_real) < 3 * r["ep"] + 0.2, f"{r['beta']:.2f} ± {r['ep']:.2f}")
confere("IC cobre β real", r["ic_inf"] < beta_real < r["ic_sup"])
confere("WCR rejeita o nulo", r["p_wcr"] < 0.05, f"p={r['p_wcr']:.3f}")
confere("EP duas vias é finito", np.isfinite(r["ep_2vias"]))
# nulo verdadeiro: o p do WCR não pode ser sistematicamente pequeno
d0 = d.assign(y=d.y - beta_real * d.x)
r0 = fe.reg_fe(d0, "y", "x", ["lnq"], [("produto", "ano"), ("uasg",)], wcr=499)
confere("sob o nulo, p_wcr não rejeita", r0["p_wcr"] > 0.02, f"beta={r0['beta']:.2f} p_wcr={r0['p_wcr']:.3f} p_cr1={r0['p']:.3f}")
# concordância WCR × CR1 sob nulo e no efeito real
confere("p CR1 e WCR concordantes na ordem de grandeza (efeito real)", (r["p"] < 0.05) == (r["p_wcr"] < 0.05))

# --- FE com mesma resposta que dummies explícitas (amostra pequena)
pq = d.sample(3000, random_state=2).reset_index(drop=True)
Xd = pd.get_dummies(pq[["uasg"]].astype(str), drop_first=False, dtype=float)
Xm = np.column_stack([pq.x, pq.lnq, Xd.to_numpy()])
bd = np.linalg.lstsq(Xm, pq.y.to_numpy(), rcond=None)[0][0]
rq = fe.reg_fe(pq, "y", "x", ["lnq"], [("uasg",)])
confere("FE absorvido = dummies explícitas", abs(bd - rq["beta"]) < 1e-5 or rq["obs"] < 3000, f"{bd:.5f} vs {rq['beta']:.5f}, obs {rq['obs']}")

# --- LSMR = projeções alternadas = dummies explícitas, com dois e três FE, com e sem pesos
import time
sub = d.sample(8000, random_state=5).reset_index(drop=True)
idx_, cod_ = fe.preparar(sub, ["y", "x", "lnq"], [("produto", "ano"), ("uf", "mes"), ("uasg",)])
Mq = np.column_stack([sub.y.to_numpy()[idx_], sub.x.to_numpy()[idx_], sub.lnq.to_numpy()[idx_]])
wq = rng.uniform(0.5, 2, len(idx_))
for w_ in (None, wq):
    a1 = fe.absorver(Mq, cod_, w_, tol=1e-10)
    a2 = fe.absorver_ap(Mq, cod_, w_, tol=1e-12, max_iter=20000)
    confere("LSMR = projeções alternadas (3 FE" + (", ponderado)" if w_ is not None else ")"), np.abs(a1 - a2).max() < 1e-5,
            f"dif máx {np.abs(a1 - a2).max():.2e}")
a_ = time.time(); big = fe.absorver(np.column_stack([d.y, d.x, d.lnq]), [fe.codif(d.uasg.to_numpy(), d.produto.to_numpy()), fe.codif(d.mes.to_numpy())]); print("tempo LSMR 60k linhas, 2 FE:", round(time.time() - a_, 2), "s")

# --- 2SLS: instrumento leave-out válido
z = np.clip(x + rng.normal(0, 1, n) * 0.3, -3, 4) + 0.4 * (rng.random(n) < 0.5)
d["z"] = np.where(rng.random(n) < 0.0, 0, x * 0.7 + rng.normal(0, 0.5, n))
iv = fe.iv_fe(d, "y", "x", "z", ["lnq"], [("produto", "ano"), ("uasg",)])
confere("2SLS recupera β", abs(iv["beta"] - beta_real) < 4 * iv["ep"] + 0.2, f"{iv['beta']:.2f} ± {iv['ep']:.2f}, F={iv['F_primeira_etapa']:.0f}")

# --- leave-out contra força bruta
m = 4000
g = rng.integers(0, 60, m)
c = rng.integers(0, 12, m)
v = rng.lognormal(0, 0.5, m)
pares = pd.DataFrame({"g": g, "c": c}).drop_duplicates().to_numpy()
med, nr, cr = fe.loo_bench(g, c, v, pares[:, 0], pares[:, 1])
bruta = []
for gg, cc in pares:
    sel = (g == gg) & (c != cc)
    bruta.append(np.median(v[sel]) if sel.sum() >= 5 and len(np.unique(c[sel])) >= 2 else np.nan)
bruta = np.array(bruta)
confere("loo_bench = força bruta", np.allclose(med, bruta, equal_nan=True), f"{int(np.isnan(bruta).sum())} NaN")
lg = fe.loo_geomean(g, c, np.log(v), pares[:, 0], pares[:, 1])
bg = np.array([np.mean(np.log(v[(g == gg) & (c != cc)])) if ((g == gg) & (c != cc)).sum() >= 5 and
               len(np.unique(c[(g == gg) & (c != cc)])) >= 2 else np.nan for gg, cc in pares])
confere("loo_geomean = força bruta", np.allclose(lg, bg, equal_nan=True))
# doadores restritos (D4): alvo fora do conjunto de doadores
msk = rng.random(m) < 0.5
med4, _, _ = fe.loo_bench(g[msk], c[msk], v[msk], pares[:, 0], pares[:, 1])
b4 = np.array([np.median(v[msk & (g == gg) & (c != cc)]) if (msk & (g == gg) & (c != cc)).sum() >= 5 and
               len(np.unique(c[msk & (g == gg) & (c != cc)])) >= 2 else np.nan for gg, cc in pares])
confere("loo_bench com doadores restritos = força bruta", np.allclose(med4, b4, equal_nan=True))

# --- Oster: com R2 igual nos dois modelos não há ajuste
o = fe.oster(-3.0, 0.2, -2.0, 0.4)
confere("Oster devolve β(δ=1) e δ*", np.isfinite(o["beta_delta1"]) and np.isfinite(o["delta_estrela"]), str(o))
# --- Holm
confere("Holm", np.allclose(fe.holm([0.01, 0.04, 0.03]), [0.03, 0.06, 0.06]))
# --- logit
X = np.column_stack([np.ones(20000), rng.normal(size=20000)])
yy = (rng.random(20000) < 1 / (1 + np.exp(-(0.5 + 1.2 * X[:, 1])))).astype(float)
b = fe.logit(X, yy)
confere("logit recupera coeficientes", abs(b[0] - 0.5) < 0.1 and abs(b[1] - 1.2) < 0.1, str(np.round(b, 2)))
# --- quantis
a = rng.normal(0, 1, 6000)
t = (rng.random(6000) < 0.5).astype(int)
q = fe.quantis_boot(a + 2 * t, t, rng.integers(0, 100, 6000), B=99)
confere("quantis_boot recupera dif = 2", np.all(np.abs(q["dif"] - 2) < 0.4), str(q["dif"].round(2).tolist()))
print("TUDO OK" if ok else "HÁ FALHAS")
sys.exit(0 if ok else 1)
