# Protocolo: número de licitantes × resultado do pregão (06/12/2026)

Réplica, para o número de licitantes, do desenho de `../efeito_sigilo_20261126/` (orçamento sigiloso). Fixado antes de qualquer
estimação de desfecho com licitantes; desvios vão para `desvios.md`. Reutiliza a biblioteca `../efeito_sigilo_20261126/sig/`.

## Pergunta e natureza
Itens com mais licitantes têm preço relativo menor ou desconto diferente, condicionalmente a produto, unidade, tempo e modo?
H0: sem associação condicional. Bicaudal. **O número de licitantes não é atribuído pelo órgão: resulta do preço esperado, do
objeto e da divulgação (simultaneidade).** Todas as estimativas são associações condicionais (dose-resposta), nunca efeito causal da
competição; não há instrumento credível, então **não há IV**. A leitura vale sob ignorabilidade da competição dentro de UASG × produto.

## Dados
- `D:\pncp_v2.db` (somente leitura), `fonte = 'dados_abertos'`, `registro_principal = 1`, como na análise do sigilo.
- Licitantes = `quantidade_fornecedores` dos bancos de PDFs (`aberto_parser-2.1.0.db`, `aberto-fechado_parser-1.9.1.db`), itens com
  `status_extracao = OK` e valor > 0, ligados por (UASG, número da compra, item). `extrair_lic.py`.
- Amostra de preço: itens de `precos.parquet` da análise do sigilo (homologados, Menor preço, valor > 0) com licitantes ligados.
- Período: o dos bancos (Aberto de 2023-04 a 2026-04; AF no que houver). Materiais; serviços exploratórios.

## Tratamento (fixado agora)
- **Contínuo (principal):** `ln_lic = ln(licitantes)`; β = variação em 100·ln(P) por 1 log-ponto de licitantes (elasticidade ×100).
- **Binário (CEM, IPW, Oster, balanço):** `alta = 1[licitantes ≥ 6]`; 6 é a mediana medida na auditoria de 05/12 (amostra pareada, sem olhar preço). No conjunto de itens de preço a mediana é 7 e `alta` cobre ~60%; o corte não foi mudado depois de ver isso.
- Sigilo, modo, SRP, benefício e ln valor estimado da compra são pré-determinados em relação a licitantes: entram como controles.

## Desfechos
Preço (como em 26/11): **D1** desconto 100·ln(estimado/homologado); **D2** preço relativo à mediana leave-out do produto × ano;
**D3** relativo à média geométrica leave-out; **D5** sobrepreço. **V1 (placebo):** 100·ln(estimado/mediana). O estimado é fixado
antes da disputa, então a associação de V1 com licitantes deve ser nula dentro de UASG × produto; se não for, a seleção contamina.
Não se aplicam: D4 (benchmark só S0), desfechos de processo P1–P3 (licitantes só existe em itens com proposta) e o estudo de eventos
(licitantes não é política que a UASG adota). Adaptação de P5: ganho da etapa fechada no AF (bloco K).

## Abordagens
1. Brutas: correlação e médias por faixa (1, 2, 3–5, 6–10, > 10); `alta` com Welch, Mann-Whitney e quantis (bootstrap de CNPJ).
2. Escada de FE (EP CR1 por CNPJ): M1 produto×ano; M2 + UF×mês + controles; M3 + UASG; M4 UASG×produto + mês; M5 compra + produto×ano.
3. CEM: produto × ano × UF × modo × quintil de quantidade, tratamento `alta`.
4. IPW/DR para `alta` (aparo [0,02; 0,98]).
5. Oster (δ*, β(δ = 1)).
6. Heterogeneidade por modo, esfera, quantidade e ano.

## Inferência
Família principal (Holm): D1 e D2 em M3 e M4 com `ln_lic` (4 testes). Bootstrap selvagem e dupla via CNPJ + produto nos principais.
Concentração: reportar clusters efetivos; regra G* ≥ 20 do projeto.

## Limites declarados
- Seleção: itens sem PDF extraído saem; cobertura medida em 05/12 (A 83–91%, AF 86–95%).
- Mediação: o resultado de interesse (preço) e licitantes são determinados juntos; não se interpreta como efeito causal.
- A contagem de proponentes não foi conferida à mão entre os modos (pendência de 05/12).
