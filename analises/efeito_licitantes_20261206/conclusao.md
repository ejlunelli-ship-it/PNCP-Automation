# Conclusão: número de licitantes × resultado do pregão (06/12/2026)

Protocolo: [protocolo.md](protocolo.md). Réplica do desenho de `../efeito_sigilo_20261126/` com licitantes no lugar do sigilo.
Base: Compras.gov.br (`dados_abertos`), materiais, 2,53 milhões de itens de preço com licitantes ligados (A 63%, AF 37%; 2023-2026).
Tabelas em `resultados/`. **Associações condicionais, não efeito causal da competição** (não há instrumento; não há IV nem estudo de eventos).

## Preço relativo (D2): associação negativa, robusta aos estimadores
β = variação em 100·ln(preço/mediana dos outros órgãos) por 1 log-ponto de licitantes (dobrar licitantes ≈ 0,69 log-ponto).
| Especificação | β | IC95 | Obs. |
|---|---|---|---|
| M1 produto×ano | −19,0 | [−20,5; −17,5] | 1,67 mi |
| M2 + UF×mês + controles | −11,9 | [−13,1; −10,6] | 1,67 mi |
| **M3 + UASG (principal)** | **−12,0** | [−13,2; −10,7] | 1,67 mi |
| **M4 UASG×produto + mês (principal)** | **−13,2** | [−15,4; −11,0] | 0,85 mi |
| M5 compra + produto×ano | −12,2 | [−13,4; −11,0] | 1,65 mi |
- p de Holm = 0 (família de 4: D1 e D2 em M3 e M4), bootstrap selvagem e dupla via CNPJ + produto concordam. Clusters efetivos 24 a 31 (≥ 20).
- Dobrar o número de licitantes se associa a ~8 a 9 log-pontos menos no preço (≈ 8%).
- Com tratamento binário `alta` (≥ 6 licitantes): CEM −13,2; CEM + FE UASG −10,9; IPW −11,3; DR −11,5; DR + FE UASG −11,1.
- Oster (D2, M3 sobre M1): δ* = 2,2 (> 1); M4: δ* = 3,8. A estimativa não é anulada por não observáveis até 2 a 4 vezes mais fortes que os observados.

## Desconto sobre o estimado (D1) e o placebo: o estimado contamina
- D1 é +27 a +33 lp maior com mais licitantes (M3 +28,7; M4 +30,1), mas **o placebo V1 falha**: o estimado relativo à mediana é +16,7 lp maior por log-ponto
  de licitantes em M3 (+16,7 em M4), mesmo dentro de UASG × produto. O estimado já difere antes da disputa, então o desconto sobre o estimado **não** serve
  para avaliar licitantes (mesmo achado do sigilo). D5 (sobrepreço) tem coeficiente desprezível (−0,0008).
- O placebo também falha nos estimadores binários (CEM +12,2; IPW +18,8): mais licitantes ocorrem em itens cujo orçamento é fixado mais alto,
  o que sugere seleção de itens e não só efeito da competição.

## Heterogeneidade de D2 (M3)
- Modo: A −13,1; AF −10,4. Quantidade: tercis iguais (−12,4; −12,2; −12,7). SRP: iguais (−12,0).
- **Sigilo:** −22,5 com orçamento sigiloso contra −10,1 com aberto. A associação é o dobro quando o teto é secreto.
- Ano: −16,5 (2023), −13,4 (2024), −10,8 (2025), −11,0 (2026): enfraquece ao longo do tempo.
- Esferas com poucos clusters efetivos (D 3,1; N 3,5; F 6,1; E 10,1): só M (226,7) é confiável.

## Limites
- Seleção: licitantes não é atribuído; resulta do objeto, do preço esperado e do estimado (o placebo falhou). A leitura causal exigiria ignorabilidade
  da competição dentro de UASG × produto, que o placebo contradiz.
- Mecânico: com preço mínimo entre propostas, mais propostas reduzem o mínimo por construção (estatística de ordem); parte do β é isso, não comportamento.
- Medida: a contagem de proponentes não foi conferida à mão entre os modos (pendência de 05/12).
- Cobertura de licitantes (83–95% dos itens do matching; em preço, 2,68 de 3,89 milhões de itens) depende da extração de PDFs; só materiais.

## Ganho da etapa fechada no AF (bloco K, adaptação de P5)
ganho = 100·ln(melhor lance aberto / melhor lance fechado) (> 0: a fechada melhora o resultado). Itens AF com licitantes e lances válidos: 871.507
(ganho médio 25,4 lp ≈ 15,3% de queda do lance, coerente com os +15,4 pp de 22/11). Coeficiente do ganho sobre ln(licitantes), por 1 log-ponto:
| Modelo | β | IC95 | Clusters efetivos |
|---|---|---|---|
| M1 produto×ano | −3,0 | [−5,0; −0,9] | 14,7 |
| M2 + UF×mês + controles | −1,7 | [−4,0; +0,7] | 16,4 |
| M3 + UASG | −1,4 | [−3,9; +1,0] | 16,0 |
| M4 UASG×produto + mês | −0,8 | [−4,7; +3,0] | 12,2 |
| M5 compra + produto×ano | +1,1 | [−1,7; +3,9] | 12,0 |
- Não há associação robusta entre licitantes e o ganho da fechada: só M1 é significativo e some com os controles; `alta` dá −2,1 (M1) a +1,5 (M5), todos não significativos.
- Por faixa de licitantes, o ganho médio tem forma de U invertido (19,8 com 1; 26,8 com 2; 28,7 com 3–5; 27,3 com 6–10; 19,9 com > 10),
  como já registrado em 22/11; descritivo, sem controle.
- Clusters efetivos abaixo de 20 em todos os modelos: leitura descritiva.
