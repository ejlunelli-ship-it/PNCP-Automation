"""Ampliação solicitada em 16/12/2026: fracasso, separado de deserção.

Reutiliza estimativas deste estudo e lê seus intermediários sem modificá-los.
"""
from pathlib import Path
import numpy as np
import pandas as pd
from consolidar import tabela

BASE = Path(__file__).resolve().parent
RES = BASE / 'resultados'


def main():
    modelos = []
    for t, nome in [('R', 'SRP'), ('S', 'Sigilo')]:
        d = pd.read_csv(RES / f'{t}_C_escada.csv')
        q = d[(d.y == 'fracassado') & d.modelo.isin(['M3', 'M4'])].copy()
        q.insert(0, 'fator', nome)
        modelos.append(q)
    q = pd.concat(modelos, ignore_index=True)
    ordem = np.argsort(q.p.to_numpy())
    ajustados = np.empty(len(q))
    ajustados[ordem] = np.minimum(1, np.maximum.accumulate(q.p.to_numpy()[ordem] * np.arange(len(q), 0, -1)))
    q['p_holm_fracasso_cr1'] = ajustados
    for c in ['beta', 'ep', 'ic_inf', 'ic_sup']:
        q[c + '_pp'] = 100 * q[c]
    q.to_csv(RES / 'fracasso_modelos.csv', index=False)
    d = pd.read_parquet('D:/isolados_v3_trabalho/dec_M.parquet', columns=['fracassado', 'deserto', 'homol', 'lic', 'srp', 'sigilo'])
    assert (d[['fracassado', 'deserto', 'homol']].sum(axis=1) == 1).all()
    d['faixa_licitantes'] = pd.cut(d.lic, [0, 1, 2, 5, 10, np.inf], labels=['1', '2', '3–5', '6–10', '11+']).astype('string').fillna('Sem contagem vinculada')
    linhas = []
    for coluna in ['srp', 'sigilo', 'faixa_licitantes']:
        for nivel, s in d.groupby(coluna, observed=True):
            linhas.append({'fator': coluna, 'nivel': nivel, 'itens_decididos': len(s),
                           'fracassados': int(s.fracassado.sum()), 'fracasso_pct': 100 * s.fracassado.mean(),
                           'desercao_pct': 100 * s.deserto.mean(), 'homologacao_pct': 100 * s.homol.mean(),
                           'cobertura_licitantes_pct': 100 * s.lic.notna().mean()})
    des = pd.DataFrame(linhas)
    des.to_csv(RES / 'fracasso_descritivas.csv', index=False)
    cobertura = d.groupby('fracassado').lic.agg(['size', 'count'])
    cobertura['cobertura_pct'] = 100 * cobertura['count'] / cobertura['size']
    cobertura.to_csv(RES / 'fracasso_cobertura_licitantes.csv')
    texto = ['# Análise de fracasso — ampliação de 16/12/2026', '',
             'Fracasso é a situação **Fracassado** do item. Deserção é apresentada separadamente. '
             'O denominador principal reúne itens de material decididos: homologados, desertos ou fracassados. '
             'Cancelados, revogados, anulados e itens em andamento não entram. Não é uma taxa de fracasso por compra.', '',
             '## Comparações ajustadas', '',
             'Coeficientes e IC95% em pontos percentuais. Os intervalos são individuais, não simultâneos. '
             'Holm foi aplicado conjuntamente aos quatro testes SRP/sigilo × M3/M4. Esta família é uma ampliação '
             'definida após observar resultados; não substitui as famílias confirmatórias originais. '
             'Não há WCR calculado para fracasso nas tabelas originais, portanto não se declara significância robusta '
             'segundo a regra completa do protocolo.', '',
             tabela(q[['fator', 'modelo', 'obs', 'beta_pp', 'ic_inf_pp', 'ic_sup_pp', 'p_holm_fracasso_cr1', 'clusters_efetivos']]), '',
             '**SRP:** associação de +1,59 p.p. em M3 e +1,49 p.p. em M4; a estimativa de M4 é imprecisa e inclui zero. '
             '**Sigilo:** associação de +1,30 p.p. em M3 e +3,69 p.p. em M4; M4 depende de somente 17,2 clusters efetivos '
             '(abaixo dos 20 exigidos pelo protocolo). Não interpretar como aumento causal de fracasso.', '',
             '## Taxas brutas e participação', '', tabela(des), '',
             'As faixas de licitantes descrevem somente a contagem vinculada dos PDFs. Ausência de contagem não significa '
             'zero licitantes. As diferenças entre faixas misturam composição dos objetos, órgãos e seleção da cobertura; '
             'não estimam o efeito de atrair um participante adicional.', '',
             '## Cobertura dos licitantes por desfecho', '', tabela(cobertura.reset_index()), '',
             'O grupo fracassado=0 reúne homologados e desertos. As taxas de cobertura tornam explícita a seleção '
             'necessária para qualquer regressão futura de fracasso sobre número de licitantes. '
             'A análise atual de preço com licitantes, restrita a homologados, não pode responder a essa pergunta.', '',
             '## Reprodução e limites', '',
             '`python analises/isolados_v3_20261214/fracasso.py`. As regressões são as já executadas neste estudo; '
             'as descritivas vêm de `D:/isolados_v3_trabalho/dec_M.parquet`. Banco original preservado. '
             'Aplicam-se as limitações de CR1, convergência e seleção documentadas no [relatório](relatorio.md).']
    (BASE / 'fracasso.md').write_text('\n'.join(texto) + '\n', encoding='utf-8')
    print(q[['fator', 'modelo', 'beta_pp', 'p_holm_fracasso_cr1']].to_string(index=False))


if __name__ == '__main__':
    main()
