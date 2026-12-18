# Tabelas para o artigo (V3)

Convenções:
- Efeitos em lp (100 × diferença de log). Negativo significa AF mais barato.
- \* p < 0,05; \*\* p < 0,01; \*\*\* p < 0,001.
- Todas as tabelas vêm de `D:\pncp_v3.db`, com cálculos em R.

## Tabela 1 — Efeito das trocas de modo (desenho de eventos C1)

**Definição do desenho:**
- **Desfecho:** índice e, média por compra em cada meia janela de 6 meses.
- **Produto:** família de material ou serviço.
- **Pesos:** de precisão, com (a, b) = (83,1; 2420,1).
- **Controles:** UASGs da mesma esfera, estáveis no modo de partida.

| | τ_AF (todos) | τ_in (A→AF) | τ_out (AF→A) | BJS |
|---|---|---|---|---|
| Estimativa | −2,43 | −1,57 | −3,17 | −2,66 |
| EP (função de influência) | 1,97 | 2,68 | 3,10 | — |
| IC95 | [−6,30; 1,44] | [−6,84; 3,70] | [−9,25; 2,92] | [−6,53; 1,19]ᵃ |
| p | 0,218 | 0,560 | 0,307 | 0,23 |
| Eventos | 158 | 77 | 81 | 158 |
| CNPJs tratados | 87 | 53 | 53 | — |
| UASGs de controle | 2.109 | 1.400 | 713 | — |
| Clusters (CNPJ) | 1.124 | 778 | 412 | — |
| G efetivo | 28,7 | 27,5 | 19,6 | — |

- ᵃ IC por bootstrap percentil de CNPJs com reestimação.
- Fonte: `resultados/06_inferencia/1_inferencias_lado_a_lado.csv` e `resultados/01_reproducao/b_BJS_reestimado.csv`.

## Tabela 2 — Sensibilidade do τ_AF à inferência

| Método | EP | IC95 | p | Clusters |
|---|---|---|---|---|
| CR1, CNPJ da tratada | 1,90 | [−6,20; 1,34] | 0,203 | 87 |
| Função de influência, CNPJ | 1,97 | [−6,30; 1,44] | 0,218 | 1.124 |
| Bootstrap conjunto de CNPJs (B = 4999) | 2,10 | [−6,27; 2,01] | 0,228 | 1.124 |
| Função de influência, UASG | 2,08 | — | 0,241 | 2.168 |
| CR1 por mês do evento | 1,77 | — | 0,180 | 27 |
| Duplo CNPJ × mês (CGM) | 1,70 | [−5,93; 1,07] | 0,165 | 27 |
| *Calibração: rejeição a 5% sob H0 (500 réplicas)* | | | 3,0%–5,4% | |

Fonte: `resultados/06_inferencia/1_inferencias_lado_a_lado.csv` e `4_calibracao_resumo.csv`.

## Tabela 3 — τ_AF por índice de preço (amostra de eventos da V2)

| Índice | τ | IC95 | p | Eventos |
|---|---|---|---|---|
| e da V2 | −2,43 | [−6,30; 1,44] | 0,218 | 158 |
| Referência produto × mês | −3,54 | [−7,85; 0,77] | 0,107 | 150 |
| Sem o próprio CNPJ na referência | −1,60 | [−5,72; 2,52] | 0,445 | 158 |
| Mediana das UASGs | −1,93 | [−5,87; 2,02] | 0,338 | 158 |
| Sem UASGs com evento na referência | −3,14 | [−6,92; 0,63] | 0,102 | 158 |
| Referência fixada no semestre pré | −1,88 | [−5,34; 1,57] | 0,285 | 157 |
| Sem corte de extremos | −4,41 | [−12,36; 3,54] | 0,277 | 158 |
| Truncado ±300 | −4,47 | [−10,74; 1,80] | 0,162 | 158 |
| Winsorizado p1/p99 | −4,41 | [−10,99; 2,17] | 0,189 | 158 |
| Corte \|e\| ≤ 100 ln 5 | −3,94\*\* | [−6,69; −1,19] | 0,005 | 158 |
| Composição fixa de produtos | −9,13\*\* | [−15,46; −2,80] | 0,005 | 48 |

- IC pela função de influência, com cluster por CNPJ.
- Fonte: `resultados/04_mensuracao/3_C1_indices_alternativos.csv`.

## Tabela 4 — Associação AF × preço entre unidades (cesta)

**Definição das regressões:**
- **Desfecho:** 100 ln P.
- **Produto:** família.
- **Controle:** ln q.
- **Peso:** um por item.
- **EP:** CR1 com cluster por CNPJ.

| Amostra | Efeitos fixos | β | EP | IC95 | Itens | Compras | UASGs | CNPJs |
|---|---|---|---|---|---|---|---|---|
| Cesta inteira | UASG + prod×trim | −5,59\*\* | 2,03 | [−9,58; −1,61] | 1.646.388 | 112.722 | 4.222 | 2.346 |
| Cesta inteira | UASG×prod + prod×trim | −3,39 | 4,25 | [−11,72; 4,93] | 1.646.388 | 112.722 | 4.222 | 2.346 |
| Com descrição PDF | UASG + prod×trim | −7,09\*\*\* | 1,66 | [−10,34; −3,84] | 1.266.421 | 93.204 | 3.854 | 2.136 |
| Com descrição PDF | UASG×prod + prod×trim | −6,49\* | 2,88 | [−12,13; −0,85] | 1.266.421 | 93.204 | 3.854 | 2.136 |
| Fixa | UASG + prod×trim | −6,99\*\* | 2,17 | [−11,24; −2,74] | 622.491 | 61.435 | 3.054 | 1.662 |
| Fixa | UASG×prod + prod×trim | −6,67\*\* | 2,03 | [−10,65; −2,70] | 622.491 | 61.435 | 3.054 | 1.662 |
| Cesta (A5, índice e) | UASG + prod×trim | −6,53\*\*\* | 1,11 | [−8,71; −4,34] | 1.282.229 | 99.145 | 4.176 | 2.310 |

- Fonte: `resultados/03_amostra_fixa/2_grade_amostra_produto_efeitos_fixos.csv`.
- **Nota:** estas estimativas são associações, não efeitos causais.

## Tabela 5 — Calibração por placebos dos painéis A2/A5 (1.000 réplicas cada)

| Painel | Desenho | Rejeição a 5%, CR1 | Rejeição a 5%, escores | DP(β placebo) ÷ EP médio | β observado | t observado | p diagnóstico (\|t\|) | p diagnóstico (\|β\|) |
|---|---|---|---|---|---|---|---|---|
| A2 | D1 | 17,3% | 9,2% | 1,52 | −4,53 | 3,65 | 0,017 | 0,070 |
| A2 | D2 | 15,0% | 12,3% | 1,33 | −4,53 | 3,65 | 0,017 | 0,025 |
| A5 | D1 | 14,8% | 12,5% | 1,37 | −6,53 | 5,86 | <0,001 | <0,001 |
| A5 | D2 | 14,3% | 12,4% | 1,30 | −6,53 | 5,86 | <0,001 | <0,001 |

- O erro de Monte Carlo das taxas é de cerca de 1,1 p.p.
- O p diagnóstico mostra a posição da estatística observada entre as réplicas placebo. Não é um teste de aleatorização
  com tamanho demonstrado.
- Fonte: `resultados/07_placebos/2_tamanho_por_metodo.csv` e `3_calibracao_estatistica_observada.csv`.

## Tabela 6 — Diagnósticos do desenho de eventos

| Diagnóstico | Estimativa | IC95 | p | Efeito mínimo detectável (80%) | TOST ±5 lp |
|---|---|---|---|---|---|
| F1: pré-tendência (−2 vs −1) | +0,25 | [−6,44; 8,11] | 0,94 | 10,4 | p 0,10 |
| F3: índice do estimado | +5,52 | [−3,87; 18,80] | 0,32 | 16,3 | — |
| F4: placebo −12 meses | −0,57 | [−10,06; 11,74] | 0,90 | 15,1 | — |
| HonestDiD original (W = 6, alvo −3,18) | — | [−9,6; 3,2] | — | — | — |
| HonestDiD M̄ = 0,5 / 1 / 2 | — | [−11,8; 5,6] / [−15,9; 10,3] / [−25,3; 20,1] | — | — | — |

Fonte: `resultados/08_tendencias/3_falsificacoes_diagnosticos.csv` e `2_honestdid_amostra_constante.csv`.

## Tabela 7 — Concentração do AF: material × comprador

**Unidade:** compra, pela classe de material principal. São 160.616 compras, 134 classes, 4.709 UASGs e 2.603 CNPJs.

| Modelo (AF = 100 se a compra é AF) | R² ajustado |
|---|---|
| Só classe de material | 0,017 |
| Só CNPJ do órgão | 0,541 |
| Só UASG | 0,848 |
| UASG + classe | 0,848 |

| Teste | Ganho de R² ajustado | p (permutação, 200) | Outro teste |
|---|---|---|---|
| H1: classe além da UASG | 0,000095 | 0,005 | Wald F(133; 2393) = 1,82, p = 8×10⁻⁸ |
| H2: UASG além da classe | 0,831 | 0,005 | — |
| H2: CNPJ além da classe | 0,524 | 0,005 | — |

- **Nota:** 0,005 é o menor p possível com 200 permutações.
- Fonte: `resultados/11_materiais_af/4_H1_material_vs_H2_comprador.json`.
