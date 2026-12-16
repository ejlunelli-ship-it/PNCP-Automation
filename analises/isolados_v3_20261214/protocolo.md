# Protocolo — efeitos isolados de SRP, orçamento sigiloso e nº de licitantes sobre `pncp_v3.db` (14/12/2026)

Escrito **antes de qualquer estimativa**. O SHA-256 deste arquivo vai para `registro_execucao.json` no início da execução.
Desvios entram em `desvios.md`, com data e motivo.

**Regra de construção (decisão do usuário, 14/12/2026): nada é reaproveitado.** Código, extrações, amostras, benchmarks e
resultados dos estudos anteriores (`efeito_sigilo_20261126`, `efeito_licitantes_20261206`, `licitantes_srp_af_20261122` e
outros) não são importados, copiados nem usados como entrada ou conferência durante a execução. Tudo é escrito de novo nesta
pasta e lido só do `D:\pncp_v3.db`. As conclusões antigas não definem nenhuma escolha aqui. Compará-las com estas é uma
etapa posterior, no relatório, e não entra nas estimativas.

## 1. Pergunta e natureza

Para cada fator F ∈ {orçamento sigiloso, SRP, nº de licitantes}: qual é a associação do fator com o resultado do pregão,
**mantendo os outros dois (e o modo de disputa) fixos**? H0: associação condicional nula. Testes bicaudais.

Os três fatores são escolhas ou resultados da unidade compradora e do mercado, não atribuições aleatórias. Toda estimativa é
**associação condicional**. A leitura causal só vale sob ignorabilidade do fator dentro do estrato do modelo (UASG × produto,
modelo M4). Licitantes é, além disso, posterior ao edital (mediador); não há instrumento crível para ele.

## 2. Dados

- `D:\pncp_v3.db`, aberto com `mode=ro&immutable=1`. Impressão (tamanho e mtime) antes e depois, no registro.
- `compras.fonte = 'dados_abertos'` (Compras.gov.br), `itens.registro_principal = 1`. Só aí há catálogo (CATMAT) e a flag de
  sigilo confiável (na fonte `pncp` ela é zerada quando o sigilo cai).
- **Produto** = `material_ou_servico | cod_item_catalogo | unidade_medida` (maiúscula, sem espaços nas pontas). A análise
  principal usa **materiais (M)**. Serviços ficam como sensibilidade.
- **Período:** ano de publicação (`data_publicacao`). Sem outro corte temporal: o limite é o que a base traz (o CATMAT some
  da fonte depois de 17/04/2026, o que trunca o catálogo sozinho).
- **Itens de preço:** `situacao_item = 'Homologado'`, `criterio_julgamento` começa com "Menor", `valor_unitario_resultado > 0`,
  catálogo presente.
- **Itens decididos:** `situacao_item` ∈ {Homologado, Deserto, Fracassado}, catálogo presente.
- **Licitantes:** `extracao_parser.quantidade_fornecedores` dos PDFs (parser 2.1.0), ligada por `integracao_parser`
  (`status = 'associado'`, `numero_controle_pncp`, `numero_item`), com `status_extracao = 'OK'` e valor ≥ 1. Se um item tem
  mais de um registro do parser, fica o de maior `parser_rowid`. Cobre Aberto (2023-04 a 2026-10) e AF/FA.
- Amostras exigem o fator do teste e os dois controles de política conhecidos. Itens com sigilo ou SRP ausente saem; a
  contagem de cada saída vai para `funil.csv`.

## 3. Variáveis

| Símbolo | Definição |
|---|---|
| `lnp` | ln do preço homologado unitário |
| D1 | 100·ln(R/P), desconto sobre o estimado (R > 0) |
| D2 | **preço relativo, principal:** 100·[ln P − ln mediana(P dos outros CNPJs, mesmo produto e ano)]. Doadores: ≥ 5 itens de ≥ 2 CNPJs, excluído o CNPJ do item |
| D3 | igual a D2 com média geométrica no lugar da mediana |
| D4 | igual a D2, doadores só com o fator = 0 (benchmark sem contágio do tratamento) |
| D5 | 1 se P > R |
| V1 | **placebo:** 100·[ln R − ln mediana dos outros]. O estimado é fixado antes da disputa; se o fator o muda dentro de UASG × produto, há seleção |
| deserto, fracassado, homol | situação final do item (amostra de decididos), em p.p. |
| `ln_lic` | ln(licitantes). `alta` = 1 se licitantes ≥ 6 (mediana medida na auditoria de 05/12; fixada aqui) |
| Sigilo S | `itens.orcamento_sigiloso` (0/1), do item |
| SRP | `compras.srp` (0/1), da compra |
| Modo | AF = 1 se `modo_disputa = 'Aberto-Fechado'`; FA = 1 se 'Fechado-Aberto'; Aberto é a referência |
| Controles de item | ln quantidade; ME/EPP (`tipo_beneficio` contém "ME/EPP"); exclusiva (começa com "Participa") |
| Controles de compra | AF, FA, ln do valor total estimado da compra (`ln_vte`, **fora** em D1, D5 e V1, porque é função de R) |

Corte de plausibilidade nos contínuos: |valor| < 100·ln 10, por desfecho, simétrico, aplicado a todas as variantes.
Sensibilidade com ln 4.

**Controles por teste (isolamento do fator):** o teste de F controla os outros dois fatores.

| Teste | Fator | Controles de política |
|---|---|---|
| T-S | S | SRP, AF, FA |
| T-R | SRP | S, AF, FA |
| T-L | `ln_lic` (e `alta`) | S, SRP, AF, FA |

S e SRP são decididos no mesmo edital que o modo, e podem ser mediadores uns dos outros. A principal os mantém como
controles; a sensibilidade J1 os retira.

## 4. Escada de efeitos fixos (todos os testes)

| Modelo | Efeitos fixos | Comparação |
|---|---|---|
| M1 | produto × ano | mesmo produto, mesmo ano |
| M2 | M1 + UF × mês + controles | + choques locais de tempo |
| **M3** | M2 + UASG | mesma UASG, outros produtos (principal) |
| **M4** | UASG × produto + mês | mesmo produto, mesma UASG (principal) |
| M5 | compra + produto × ano | itens da mesma compra; **só T-S e T-L** |

**M5 não é identificado para SRP**, que é constante na compra (nenhum item da compra varia). Registrado como "não
identificado", sem estimativa.

## 5. Inferência

- MQO por item; EP **CR1 agrupado por CNPJ do órgão**, t com G − 1 graus de liberdade.
- Nos modelos principais: bootstrap selvagem restrito por CNPJ (nulidade imposta; pesos de Webb de 6 pontos; B = 999), p
  bilateral por |t*|, e EP em duas vias (CNPJ e produto, inclusão-exclusão).
- **Número efetivo de clusters** da variação identificadora: 1/Σ s_g², com s_g a parcela do Σ x̃² do CNPJ g (x̃ = fator
  residualizado nos efeitos fixos e controles). Regra do estudo: só se chama de robusta a significância em que CR1 e WCR
  rejeitam a 5% **e** o número efetivo é ≥ 20.
- **Famílias de Holm (α = 5%)**, uma por teste: D1, D2 e `homol` × M3, M4 (6 testes). Em T-L, com `ln_lic`, a família é
  D1 e D2 × M3, M4 (4 testes). O desfecho de processo `homol` não existe em T-L (licitantes só existe em itens com proposta).
- Diferença mínima detectável (80% de poder, 5%): 2,8·EP.

## 6. Abordagens (cada uma com o mesmo desfecho e controles do teste)

A. **Descritivas e balanço:** médias por nível do fator, diferença padronizada das covariáveis, concentração por CNPJ.
B. **Testes brutos:** Welch, Mann–Whitney e Kolmogorov–Smirnov entre níveis do fator (para `ln_lic`, entre `alta` = 1 e 0), e
   diferenças dos quantis 10/25/50/75/90 com bootstrap por CNPJ.
C. **Escada M1–M5** (§4), todos os desfechos de preço e de processo.
D. **CEM** (pareamento exato grosso): célula = produto × ano × UF × modo × quintil de ln quantidade; ATT com pesos; versão
   com FE de UASG. Tratamento binário (S, SRP, `alta`).
E. **IPW (Hájek) e duplamente robusto:** logit do fator com UF, ano, modo, esfera, grupo CATMAT (2 dígitos), os outros
   fatores, ME/EPP, exclusiva, decis de ln quantidade e de ln_vte; aparo do escore em [0,02; 0,98]; DR com FE produto × ano e
   UF × mês, e DR + UASG.
F. **Oster (2019):** β(δ = 1) e δ* para β = 0, com R²máx = 1,3·R̃², de M3 e M4 contra o modelo só com produto × ano e contra o
   bruto.
G. **Variável instrumental (T-S e T-R):** 2SLS com FE (UASG × produto + produto × trimestre; e UASG + produto × ano + UF × mês).
   Instrumento = parcela do fator na UASG × trimestre, sem a própria compra (*leave-out*). Não se aplica a T-L.
H. **Estudo de eventos (T-S e T-R):** UASGs que mudam de política, com a parcela do fator calculada sobre os itens decididos da
   UASG em cada trimestre observado. **Adoção:** ≤ 10% em todos os trimestres antes e ≥ 50% em todos depois. **Abandono:**
   ≥ 90% em todos antes e ≤ 50% em todos depois. Mínimo de 2 trimestres observados de cada lado. Controles da adoção: UASGs
   que nunca passam de 10%; do abandono: UASGs que nunca caem abaixo de 90%. Por limite de memória, **25% dos controles**
   (sorteio fixo, semente 20261214) entram nas pilhas. DiD empilhado por coorte, janela ±4 trimestres, sem covariáveis, FE
   (pilha × UASG × produto) e (pilha × produto × trimestre); coeficientes de evento (referência k = −1) com teste conjunto das
   pré-tendências. Bootstrap selvagem com B = 499 no DiD. Não se aplica a T-L (licitantes não é política da UASG).
I. **Heterogeneidade (M3):** por modo, esfera, ano, terço de quantidade, e a interação com cada um dos outros fatores.
J. **Sensibilidades (M3):** J1 sem os outros fatores como controle; J2 sem `ln_vte`; J3 corte ln 4; J4 peso igual por compra;
   J5 sem o maior CNPJ; J6 só Aberto e só AF; J7 produtos com ≥ 20 CNPJs doadores; J8 EP por UASG; J9 winsorização 1/99;
   J10 serviços.
K. **Desfechos dos PDFs, só no Aberto-Fechado** (T-S e T-R): ln licitantes, ganho da etapa fechada
   100·ln(melhor lance aberto / min(aberto, fechado)) e indicador de a fechada melhorar o preço.
L. **Licitantes como desfecho do SRP e do sigilo** (T-S e T-R), em itens com licitantes ligados, M1–M4: ln_lic.
M. **Ganho da fechada × ln_lic (T-L, AF):** mesma ideia do bloco K, com `ln_lic` como regressor.

## 7. Desenho específico do SRP (T-R)

O registro de preços (art. 82 da Lei 14.133/2021) cria uma ata com preços válidos por até 1 ano (prorrogável por mais 1), em que
a administração não é obrigada a comprar e as quantidades são estimadas. Três canais com sinais distintos:

1. **Opção sem obrigação:** o fornecedor assume risco de demanda e de variação de custo, o que tende a elevar preços. Prevê
   preço relativo **maior** e **mais** fracasso/deserção.
2. **Escala e agregação:** SRP agrega demandas de vários órgãos, com quantidades estimadas maiores, o que tende a reduzir
   preço. Prevê preço relativo **menor**, sobretudo nos tercis altos de quantidade.
3. **Seleção do objeto:** a unidade usa SRP em itens recorrentes e padronizados, que já têm preço baixo. É o confundidor
   principal; M4 (UASG × produto) o absorve em parte.

Hipótese principal (H_R): D2 em M3 e M4 ≠ 0. A direção não é fixada por pré-registro, porque os canais 1 e 2 se opõem.

**Por que M4 é o estimador de referência:** o SRP é decidido por compra, mas a mesma UASG compra o mesmo produto ora com SRP
ora sem. O contraste dentro de UASG × produto absorve o canal 3 se ele for constante no par. Não absorve mudanças no tempo da
política da UASG, e por isso o bloco H (adoção e abandono de SRP) é o complemento.

**Validade do placebo V1:** o estimado em SRP é o de quantidades estimadas, e a pesquisa de preço de referência pode diferir
(preço de ata). Se V1 ≠ 0 em M4, o desconto sobre o estimado (D1) não serve para o SRP, e vale só D2–D4.

**Contágio do benchmark:** D4 usa só doadores não-SRP. Se D2 e D4 divergirem, o benchmark está contaminado pelo fator.

**Mediação por licitantes:** SRP pode mudar a participação. O bloco L estima o efeito do SRP em ln_lic; o preço **não** é
controlado por licitantes (mediador). A decomposição aparece só como diferença descritiva D2(M3) com e sem `ln_lic` na
mesma amostra.

## 8. Leitura e limites declarados

- Associação condicional. Não significância não prova equivalência; a diferença mínima detectável acompanha cada nulo.
- Seleção por homologação: o preço só existe em itens homologados. O desfecho `homol` estima a seleção.
- Concentração: um ente pode dominar o fator (clusters efetivos < 20 → leitura descritiva).
- Cobertura de licitantes depende da extração de PDFs (Aberto de 2023-04 a 2026-10; AF/FA no que houver); o contrato de
  contagem de proponentes entre os modos **não foi conferido à mão** (pendência de 06/12).
- Decisões do `pncp.db` foram atualizadas até 11/12/2026, mas as 69.806 compras publicadas antes de 07/06/2024 não foram
  reatualizadas, e a fonte `pncp` mantém muitos itens "Em andamento". Aqui só entra `dados_abertos`.
- Itens sem catálogo (CATMAT ausente em 2026 depois de 17/04) saem; a seleção por catálogo é registrada no funil.

## 9. Saídas

`resultados/*.csv`, `funil.csv`, `registro_execucao.json` (impressão do banco, hashes dos scripts e do protocolo, sementes,
tempos), `relatorio.md` e `conclusao.md`. Intermediários em `D:\isolados_v3_trabalho\`. Sementes: 20261214.
