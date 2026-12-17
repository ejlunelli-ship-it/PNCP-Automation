# Conclusão: orçamento sigiloso × aberto (26/11/2026)

Detalhes, tabelas e ressalvas no [relatório](relatorio.md). Base: Compras.gov.br (`fonte = 'dados_abertos'`) do
`pncp_v2.db`, de 2023 a 2026, materiais. São 3,9 milhões de itens homologados e 4,6 milhões decididos.

## Preço pago: sem efeito detectável

- **Resultado:** o preço homologado relativo ao que outros órgãos pagam pelo mesmo produto e ano não difere entre
  sigilosos e abertos.
  - **D2:** M3 −0,1 lp [−2,1; 1,9]; M4 +0,5 lp [−1,1; 2,0]; p de Holm = 1, com WCR e duas vias concordando.
- **Mesmas conclusões com:** mediana, média geométrica e benchmark só de abertos (D2, D3, D4), CEM, IPW, DR, Oster e
  IV.
- **Efeito descartado:** um ganho de preço maior que cerca de 2 lp.
- **Sinais marginais, só em subamostras:** reduções de 1 a 2,6 lp em compras mistas (M5), nos produtos com ≥ 20 CNPJs
  doadores e com cota exclusiva. Não passam por correção múltipla; ficam como hipóteses.

## Desconto sobre o estimado: artefato do estimado

- **O que se observa:** D1 é +3,9 lp maior com sigilo em M3 (p de Holm < 0,001).
- **Por que é artefato:** o placebo V1 mostra que o estimado dos sigilosos já é +2,4 a +5,3 lp mais alto. Dentro de
  UASG × produto, desaparecem tanto o desconto a mais (D1 +1,1, p = 0,26) quanto o estimado mais alto (V1 −0,3).
- **Consequência:** "desconto sobre o estimado" não serve para avaliar o sigilo.

## Desfecho do processo: o efeito robusto

| Desfecho | M3 | M4 | IV |
|---|---|---|---|
| Fracassado | +1,3 p.p. | +3,7 p.p. | +3,2 p.p. |
| Deserto | −1,3 p.p. | −1,1 p.p. | −1,6 p.p. |
| Homologado | — | −2,6 p.p. (p de Holm 0,005) | — |

- **Homologações acima do estimado:** +0,8 p.p. numa base de 0,18%.
- **Fornecedores (PDFs, Aberto-Fechado):** cerca de 20% a mais com sigilo (M3; 9% em M4).
- **Mediação descritiva:** o pequeno ganho de preço na amostra AF some quando se controla a participação.
- **Leitura:** o teto oculto atrai mais participantes, mas mais propostas ficam acima do valor secreto e o item
  fracassa. É um custo administrativo (repetição do processo) que não aparece no preço.

## Limites

- **Seleção:** o sigilo não é aleatório.
- **Concentração:** um ente tem 30% dos sigilosos; os clusters efetivos são cerca de 40 em M3 e de 12 a 17 em M4.
- **Composição:** ME/EPP é muito menos frequente com sigilo.
- **Estudo de eventos:** com adoções e abandonos da política pela UASG, rejeita as pré-tendências, então não valida
  tendências paralelas.
- **Escopo:** serviços (CATSER) são exploratórios.

A interpretação causal vale sob ignorabilidade do sigilo dentro de UASG × produto.
