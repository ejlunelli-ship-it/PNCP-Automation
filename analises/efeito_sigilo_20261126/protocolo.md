# Protocolo — orçamento sigiloso × aberto e o resultado do pregão (26/11/2026)

Fixado antes de qualquer estimação de desfecho por sigilo. Desvios vão para `desvios.md`.

## Pergunta

O orçamento sigiloso (art. 24 da Lei 14.133/2021) muda o resultado do pregão eletrônico? H0: sem diferença
condicional entre itens com orçamento sigiloso (S = 1) e aberto (S = 0). Testes bicaudais.

## Dados

- `D:\pncp_v2.db`, somente leitura (`mode=ro`), `registro_principal = 1`.
- **Somente `fonte = 'dados_abertos'` (Compras.gov.br).** Na fonte `pncp`, os sigilosos têm estimado sempre nulo
  e quase nunca aparecem homologados (84 mil de 2,2 milhões de materiais). Isso indica que a flag é zerada
  quando o sigilo é levantado, o que tornaria S função do próprio desfecho; ver docs/06.
- A unidade de análise é o item. O produto é `cod_item_catalogo × unidade_medida` e o período, o ano de publicação.

## Desfechos

Preço (itens homologados, critério Menor preço, valores > 0):

- **D1 — desconto:** `100·ln(estimado/homologado)` (log-pontos). Também em %, como `100·(1 − h/e)`.
- **D2 — preço relativo à mediana:** `100·ln(p / mediana leave-out)`. A mediana é a do produto × ano, calculada
  sobre os outros CNPJs, com ≥ 5 itens doadores de ≥ 2 CNPJs. Não depende do estimado.
- **D3 — preço relativo à média geométrica leave-out**, no mesmo grupo e com as mesmas regras.
- **D4 — preço relativo à mediana de doadores só S = 0.** Afasta o contágio do benchmark pelos sigilosos.
- **D5 — sobrepreço:** indicador `homologado > estimado`.

Desfechos de processo (todos os itens decididos: homologado, deserto ou fracassado):

- **P1 — deserto**, **P2 — fracassado**, **P3 — homologado**.
- **P4 — número de fornecedores (PDF):** só no Aberto-Fechado, com parser OK.
- **P5 — ganho da etapa fechada (PDF):** só no Aberto-Fechado.

**Placebo/validade:** **V1** `100·ln(estimado / mediana leave-out dos homologados)`. Se o estimado dos sigilosos
for construído de outro jeito, D1 fica viesado e a comparação válida passa a ser a de D2–D4.

## Abordagens

1. **Diferenças brutas:** Welch, Mann-Whitney, Kolmogorov-Smirnov e diferenças de quantis (10/25/50/75/90),
   com IC por bootstrap de CNPJ.
2. **Regressões com efeitos fixos de alta dimensão** (MQO, EP CR1 por CNPJ, t com G−1 gl), em escada:
   - M1: produto × ano;
   - M2: M1 + UF × mês + controles;
   - M3: M2 + UASG;
   - M4: UASG × produto + mês (variação dentro da unidade e do produto);
   - M5: compra + produto × ano (itens da mesma compra com sigilo diferente).

   Controles: ln quantidade, modo de disputa, SRP, benefício ME/EPP e ln valor estimado total da compra
   (este último só nos desfechos de preço que não dependem do estimado).
3. **Pareamento exato grosso (CEM):** produto × ano × UF × modo × quintil de quantidade. ATT com pesos e
   bootstrap de CNPJ.
4. **IPW / duplamente robusto:** propensão logística com UF, ano, modo, esfera, classe, SRP, benefício e
   ln quantidade. Aparo em [0,02; 0,98].
5. **Sensibilidade a não observáveis:** Oster (2019), com δ* e β(δ = 1, R²max = 1,3·R̃²).
6. **Estudo de eventos/DiD nas UASGs que mudam de política:** a participação de sigilosos na UASG × trimestre
   salta de < 10% para > 50% de forma persistente (adoção), ou o inverso. Desfecho: D2 dentro de
   UASG × produto. Se houver suporte, estimador por coortes empilhadas.
7. **Heterogeneidade:** modo (Aberto × Aberto-Fechado), esfera, quantidade e ano.

## Inferência

O EP de referência é CR1 por CNPJ. Sensibilidades: bidirecional CNPJ + produto e bootstrap selvagem por CNPJ
nos modelos principais. A família principal (Holm) tem 6 testes: D1, D2 e P3 em M3 e em M4. Como S é escolha
do órgão, todas as estimativas são associações condicionais; a leitura causal depende de M4, M5, do DiD e
de Oster.
