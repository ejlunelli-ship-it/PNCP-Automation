"""Mundo sintético com efeito conhecido: roda preparar.py e estimar.py numa pasta temporária e confere.

DGP: o sigilo reduz o preço em 3 log-pontos (TAU_P) e aumenta a deserção em 2 p.p. (TAU_D). As UASGs caras usam
mais sigilo, o que confunde a diferença bruta. O estimado dos sigilosos é inflado em 5 lp, então o efeito em D1 é
5 + 3 = 8 lp e o placebo V1 é +5.
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
import pandas as pd

TAU_P, TAU_D, INFLA = -3.0, 0.02, 5.0
AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def gerar(pasta, n=120_000, semente=3):
    rng = np.random.default_rng(semente)
    ncnpj, nprod = 250, 150
    uasg_cnpj = np.repeat(np.arange(ncnpj), 2)
    fe_u = rng.normal(0, 15, uasg_cnpj.size)
    pol = 1 / (1 + np.exp(-(fe_u / 10 - 1)))                 # UASG cara → mais sigilo
    ncompras = 12_000
    cu = rng.integers(0, uasg_cnpj.size, ncompras)
    data = pd.to_datetime("2023-01-01") + pd.to_timedelta(rng.integers(0, 1000, ncompras), "D")
    sig_c = (rng.random(ncompras) < pol[cu]).astype(int)
    comp = rng.integers(0, ncompras, n)
    prod = rng.integers(0, nprod, n)
    base = rng.normal(4, 1.5, nprod)
    sig = np.where(rng.random(n) < 0.9, sig_c[comp], 1 - sig_c[comp])   # alguma variação dentro da compra
    u = cu[comp]
    lnp_true = base[prod] + fe_u[u] / 100
    lnp = lnp_true + TAU_P / 100 * sig + rng.normal(0, 0.2, n)
    est = np.exp(lnp_true + 0.25 + INFLA / 100 * sig + rng.normal(0, 0.1, n))
    p_des = 0.08 + TAU_D * sig + 0.02 * (fe_u[u] > 0)
    r = rng.random(n)
    sit = np.where(r < p_des, "Deserto", np.where(r < p_des + 0.07, "Fracassado", "Homologado"))
    d = pd.DataFrame({
        "ncp": "C" + comp.astype(str), "numero_item": np.arange(n), "uasg_item": "U" + u.astype(str),
        "catmat": prod.astype(str), "ms": "M", "classe": (prod % 30 + 6500).astype(str), "pdm": "1", "unid": "UN",
        "criterio": "Menor preço", "beneficio": np.where(rng.random(n) < 0.5, "Participação exclusiva para ME/EPP", "Não se aplica"),
        "sigilo": sig, "situacao_item": sit, "homologado": (sit == "Homologado").astype(int),
        "quantidade": rng.integers(1, 100, n).astype(float), "estimado": est, "tem_resultado": 1,
        "homologado_valor": np.where(sit == "Homologado", np.exp(lnp), np.nan), "data_resultado": "",
        "cod_fornecedor": "F", "uasg": "U" + u.astype(str), "cnpj": "J" + uasg_cnpj[u].astype(str),
        "esfera": np.where(uasg_cnpj[u] % 3 == 0, "F", "M"), "poder": "E", "uf": "UF" + (uasg_cnpj[u] % 8).astype(str),
        "modo": np.where(comp % 3 == 0, "Aberto-Fechado", "Aberto"), "srp": comp % 2,
        "vte_compra": rng.lognormal(10, 1, ncompras)[comp], "data_publicacao": data[comp].strftime("%Y-%m-%dT00:00:00"),
        "data_abertura_proposta": ""})
    d.to_parquet(f"{pasta}/itens.parquet", index=False)
    af = d[(d.modo == "Aberto-Fechado") & (d.situacao_item == "Homologado")]
    pa = pd.DataFrame({"ncp": af.ncp, "numero_item": af.numero_item, "n_forn": rng.integers(1, 15, len(af)).astype(float),
                       "lance_aberto": af.homologado_valor * 1.15, "lance_fechado": af.homologado_valor * 1.02,
                       "lance_aberto_val": np.nan, "lance_fechado_val": np.nan, "estimado_pdf": af.estimado,
                       "lance_aceito": af.homologado_valor, "valor_negociado_aceito": np.nan, "quantidade_desclassificados": 0,
                       "modo_pdf": "Aberto-Fechado", "status_extracao": "OK", "criterio_pdf": "Menor Preço"})
    pa.to_parquet(f"{pasta}/parser.parquet", index=False)


def main():
    tmp = tempfile.mkdtemp(prefix="sigilo_teste_")
    res = os.path.join(tmp, "res")
    gerar(tmp)
    env = {**os.environ, "SIGILO_TRAB": tmp, "SIGILO_RES": res}
    py = sys.executable
    subprocess.run([py, "preparar.py"], cwd=AQUI, env=env, check=True, stdout=subprocess.DEVNULL)
    subprocess.run([py, "estimar.py"] + sys.argv[1:], cwd=AQUI, env=env, check=True, stdout=subprocess.DEVNULL)
    c = pd.read_csv(f"{res}/C_escada.csv")
    falhas = []

    def conf(rot, v, alvo, tol):
        ok = abs(v - alvo) <= tol
        print(f"{'ok ' if ok else 'FALHA'} {rot}: {v:.2f} (alvo {alvo}, tol {tol})")
        if not ok:
            falhas.append(rot)

    g = lambda y, m: float(c[(c.y == y) & (c.modelo == m)].beta.iloc[0])
    # D2 usa benchmark que mistura os dois grupos; o efeito no preço relativo continua TAU_P dentro de UASG
    conf("D2 M3", g("D2", "M3"), TAU_P, 1.0)
    conf("D2 M4", g("D2", "M4"), TAU_P, 1.0)
    conf("D2 M5", g("D2", "M5"), TAU_P, 1.0)
    conf("D1 M4", g("D1", "M4"), INFLA - TAU_P, 1.0)
    conf("V1 M4", g("V1", "M4"), INFLA, 1.0)
    conf("deserto M4", g("deserto", "M4"), TAU_D, 0.01)
    bruto = float(pd.read_csv(f"{res}/B_testes_brutos.csv").set_index("y").loc["D2", "dif"])
    print(f"   bruto D2 (confundido, esperado > {TAU_P}): {bruto:.2f}")
    if bruto <= TAU_P + 1:
        falhas.append("confusão não aparece no bruto")
    print("resultados em", res)
    sys.exit(1 if falhas else 0)


if __name__ == "__main__":
    main()
