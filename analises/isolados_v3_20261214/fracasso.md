# Análise de fracasso — ampliação de 16/12/2026

Fracasso é a situação **Fracassado** do item. Deserção é apresentada separadamente. O denominador principal reúne itens de material decididos: homologados, desertos ou fracassados. Cancelados, revogados, anulados e itens em andamento não entram. Não é uma taxa de fracasso por compra.

## Comparações ajustadas

Coeficientes e IC95% em pontos percentuais. Os intervalos são individuais, não simultâneos. Holm foi aplicado conjuntamente aos quatro testes SRP/sigilo × M3/M4. Esta família é uma ampliação definida após observar resultados; não substitui as famílias confirmatórias originais. Não há WCR calculado para fracasso nas tabelas originais, portanto não se declara significância robusta segundo a regra completa do protocolo.

| fator | modelo | obs | beta_pp | ic_inf_pp | ic_sup_pp | p_holm_fracasso_cr1 | clusters_efetivos |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SRP | M3 | 3.844e+06 | 1.595 | 0.7383 | 2.452 | 0.0007995 | 141.4 |
| SRP | M4 | 2.404e+06 | 1.494 | -0.2871 | 3.274 | 0.1001 | 84.93 |
| Sigilo | M3 | 3.844e+06 | 1.305 | 0.3583 | 2.252 | 0.01383 | 43.66 |
| Sigilo | M4 | 2.404e+06 | 3.692 | 2.235 | 5.149 | 2.9e-06 | 17.16 |

**SRP:** associação de +1,59 p.p. em M3 e +1,49 p.p. em M4; a estimativa de M4 é imprecisa e inclui zero. **Sigilo:** associação de +1,30 p.p. em M3 e +3,69 p.p. em M4; M4 depende de somente 17,2 clusters efetivos (abaixo dos 20 exigidos pelo protocolo). Não interpretar como aumento causal de fracasso.

## Taxas brutas e participação

| fator | nivel | itens_decididos | fracassados | fracasso_pct | desercao_pct | homologacao_pct | cobertura_licitantes_pct |
| --- | --- | --- | --- | --- | --- | --- | --- |
| srp | 0 | 980771 | 109108 | 11.12 | 3.401 | 85.47 | 63.89 |
| srp | 1 | 3127558 | 366107 | 11.71 | 3.725 | 84.57 | 73.41 |
| sigilo | 0 | 3195123 | 311653 | 9.754 | 3.605 | 86.64 | 70.24 |
| sigilo | 1 | 913206 | 163562 | 17.91 | 3.796 | 78.29 | 74.29 |
| faixa_licitantes | 1 | 211520 | 95624 | 45.21 | 0 | 54.79 | 100 |
| faixa_licitantes | 11+ | 694313 | 22349 | 3.219 | 0 | 96.78 | 100 |
| faixa_licitantes | 2 | 268724 | 70057 | 26.07 | 0 | 73.93 | 100 |
| faixa_licitantes | 3–5 | 841332 | 108171 | 12.86 | 0 | 87.14 | 100 |
| faixa_licitantes | 6–10 | 906712 | 53563 | 5.907 | 0 | 94.09 | 100 |
| faixa_licitantes | Sem contagem vinculada | 1185728 | 125451 | 10.58 | 12.64 | 76.78 | 0 |

As faixas de licitantes descrevem somente a contagem vinculada dos PDFs. Ausência de contagem não significa zero licitantes. As diferenças entre faixas misturam composição dos objetos, órgãos e seleção da cobertura; não estimam o efeito de atrair um participante adicional.

## Cobertura dos licitantes por desfecho

| fracassado | size | count | cobertura_pct |
| --- | --- | --- | --- |
| 0 | 3633114 | 2572837 | 70.82 |
| 1 | 475215 | 349764 | 73.6 |

O grupo fracassado=0 reúne homologados e desertos. As taxas de cobertura tornam explícita a seleção necessária para qualquer regressão futura de fracasso sobre número de licitantes. A análise atual de preço com licitantes, restrita a homologados, não pode responder a essa pergunta.

## Reprodução e limites

`python analises/isolados_v3_20261214/fracasso.py`. As regressões são as já executadas neste estudo; as descritivas vêm de `D:/isolados_v3_trabalho/dec_M.parquet`. Banco original preservado. Aplicam-se as limitações de CR1, convergência e seleção documentadas no [relatório](relatorio.md).
