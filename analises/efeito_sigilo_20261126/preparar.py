"""Monta as amostras analíticas a partir de D:/efeito_sigilo_trabalho/itens.parquet.

- decididos.parquet: itens decididos (Homologado/Deserto/Fracassado) com catálogo, desfechos de processo.
- precos.parquet: itens homologados, Menor preço, valores > 0, com desfechos de preço D1–D5 e V1.
Funil em resultados/funil.csv.
"""
import json
import os

import numpy as np
import pandas as pd

sys_out = __import__("sys").stdout
if hasattr(sys_out, "reconfigure"):
    sys_out.reconfigure(encoding="utf-8")

from sig.benchmark import loo

TRAB = os.environ.get("SIGILO_TRAB", "D:/efeito_sigilo_trabalho")
RES = os.environ.get("SIGILO_RES", os.path.join(os.path.dirname(os.path.abspath(__file__)), "resultados"))
LIM = np.log(10)          # corte de plausibilidade |ln razão| < ln 10, simétrico


def main():
    os.makedirs(RES, exist_ok=True)
    usar = ["ncp", "numero_item", "uasg_item", "catmat", "ms", "classe", "unid", "criterio", "beneficio", "sigilo",
            "situacao_item", "quantidade", "estimado", "homologado_valor", "cod_fornecedor", "uasg", "cnpj", "esfera",
            "uf", "modo", "srp", "vte_compra", "data_publicacao"]
    d = pd.read_parquet(f"{TRAB}/itens.parquet", columns=usar)
    funil = [("itens dados_abertos (registro_principal = 1)", len(d), int(d.sigilo.eq(1).sum()))]

    def reg(rot, x):
        funil.append((rot, len(x), int(x.sigilo.eq(1).sum())))

    d = d[d.sigilo.isin([0, 1]) & d.catmat.notna() & (d.catmat.astype(str) != "")]
    reg("com catálogo e flag de sigilo", d)
    d["ano"] = d.data_publicacao.str[:4].astype(int)
    d["mes"] = d.data_publicacao.str[:7]
    d["tri"] = d.ano.astype(str) + "T" + ((d.data_publicacao.str[5:7].astype(int) - 1) // 3 + 1).astype(str)
    d["produto"] = d.ms.astype(str) + "|" + d.catmat.astype(str) + "|" + d.unid.astype(str).str.upper().str.strip()
    d["cnpj"] = d.cnpj.fillna("NA")
    d["uasg"] = d.uasg_item.fillna(d.uasg).astype(str)
    d["lnq"] = np.log(d.quantidade.where(d.quantidade > 0))
    d["ln_vte"] = np.log(d.vte_compra.where(d.vte_compra > 0))
    d["me_epp"] = d.beneficio.astype(str).str.contains("ME/EPP").astype(int)
    d["exclusiva"] = d.beneficio.astype(str).str.startswith("Participa").astype(int)
    d["af"] = (d.modo.astype(str) == "Aberto-Fechado").astype(int)
    d["fa"] = (d.modo.astype(str) == "Fechado-Aberto").astype(int)
    d["srp"] = d.srp.fillna(0).astype(int)
    d["menor_preco"] = d.criterio.astype(str).str.startswith("Menor").astype(int)

    dec = d[d.situacao_item.isin(["Homologado", "Deserto", "Fracassado"])].copy()
    reg("decididos (homologado, deserto ou fracassado)", dec)
    dec["deserto"] = (dec.situacao_item == "Deserto").astype(int)
    dec["fracassado"] = (dec.situacao_item == "Fracassado").astype(int)
    dec["homol"] = (dec.situacao_item == "Homologado").astype(int)
    cols_dec = ["ncp", "numero_item", "uasg", "cnpj", "esfera", "uf", "modo", "af", "fa", "srp", "me_epp", "exclusiva",
                "menor_preco", "ms", "classe", "produto", "ano", "mes", "tri", "lnq", "ln_vte", "sigilo", "deserto",
                "fracassado", "homol", "estimado"]
    dec[cols_dec].to_parquet(f"{TRAB}/decididos.parquet", index=False)

    p = dec[(dec.homol == 1) & (dec.menor_preco == 1)].copy()
    reg("homologados, Menor preço", p)
    del d
    p = p[(p.homologado_valor > 0)]
    reg("valor homologado > 0", p)
    p["lnp"] = np.log(p.homologado_valor)
    # benchmarks leave-out por produto × ano
    p["g"] = pd.factorize(p.produto + "#" + p.ano.astype(str))[0]
    p["c"] = pd.factorize(p.cnpj)[0]
    b_all = loo(p.g, p.c, p.homologado_valor, p.g, p.c)
    s0 = p.sigilo.to_numpy() == 0
    b_s0 = loo(p.g[s0], p.c[s0], p.homologado_valor[s0], p.g, p.c)
    for nome, b in (("all", b_all), ("s0", b_s0)):
        p[f"med_{nome}"] = b.mediana.to_numpy()
        p[f"mlog_{nome}"] = b.media_log.to_numpy()
        p[f"nd_{nome}"] = b.n_outros.to_numpy()
        p[f"cd_{nome}"] = b.cnpjs_outros.to_numpy()
    sup_all = (p.nd_all >= 5) & (p.cd_all >= 2)
    sup_s0 = (p.nd_s0 >= 5) & (p.cd_s0 >= 2)
    tem_e = p.estimado > 0
    p["D1"] = np.where(tem_e, 100 * np.log(p.estimado.where(tem_e) / p.homologado_valor), np.nan)
    p["D1_pct"] = np.where(tem_e, 100 * (1 - p.homologado_valor / p.estimado.where(tem_e)), np.nan)
    p["D2"] = np.where(sup_all, 100 * (p.lnp - np.log(p.med_all)), np.nan)
    p["D3"] = np.where(sup_all, 100 * (p.lnp - p.mlog_all), np.nan)
    p["D4"] = np.where(sup_s0, 100 * (p.lnp - np.log(p.med_s0)), np.nan)
    p["D5"] = np.where(tem_e, (p.homologado_valor > p.estimado * (1 + 1e-9)).astype(float), np.nan)
    p["V1"] = np.where(sup_all & tem_e, 100 * (np.log(p.estimado.where(tem_e)) - np.log(p.med_all)), np.nan)
    # corte simétrico de plausibilidade (|log| < ln 10) por desfecho; contínuos ficam NaN fora do corte
    lim = 100 * LIM
    cortes = {}
    for col in ("D1", "D2", "D3", "D4", "V1"):
        fora = p[col].abs() >= lim
        cortes[col] = {"fora_s0": int((fora & s0).sum()), "fora_s1": int((fora & ~s0).sum()),
                       "validos_s0": int((p[col].notna() & ~fora & s0).sum()),
                       "validos_s1": int((p[col].notna() & ~fora & ~s0).sum())}
        p.loc[fora, col] = np.nan
    p["D1_pct"] = p.D1_pct.where(p.D1.notna())
    p["D5"] = p.D5.where(p.D1.notna())
    reg("preços: com D2 (suporte do benchmark e corte)", p[p.D2.notna()])
    reg("preços: com D1 (estimado > 0 e corte)", p[p.D1.notna()])
    keep = ["ncp", "numero_item", "uasg", "cnpj", "esfera", "uf", "modo", "af", "fa", "srp", "me_epp", "exclusiva",
            "ms", "classe", "produto", "ano", "mes", "tri", "lnq", "ln_vte", "sigilo", "estimado", "homologado_valor",
            "lnp", "D1", "D1_pct", "D2", "D3", "D4", "D5", "V1", "cod_fornecedor", "nd_all", "cd_all"]
    p[keep].to_parquet(f"{TRAB}/precos.parquet", index=False)
    pd.DataFrame(funil, columns=["etapa", "itens", "sigilosos"]).to_csv(f"{RES}/funil.csv", index=False)
    with open(f"{RES}/cortes.json", "w", encoding="utf-8") as f:
        json.dump(cortes, f, ensure_ascii=False, indent=2)
    print(pd.DataFrame(funil, columns=["etapa", "itens", "sigilosos"]).to_string())
    print(json.dumps(cortes, indent=1))


if __name__ == "__main__":
    main()
