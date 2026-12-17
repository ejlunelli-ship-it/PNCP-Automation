# Métodos da 2ª versão (X1, X2, P1–P9)

Notação: lp = log-pontos (100 × diferença de logaritmos). τ = efeito do Aberto-Fechado (AF) com sinal, como na 1ª
versão. Cluster de referência = CNPJ do órgão. Semente 20261217.

## X1 — Licitantes e lances (`R/X1_extrair_lances_licitantes.R`)

- `licitantes_parser`: 30.783.373 linhas, gravadas com a chave do item no PDF
  (`origem_banco|uasg|numero_compra|item|grupo`), CNPJ do licitante (`chave_documento`), vencedor, desclassificado, nº de
  lances, melhor lance e valor ofertado. A chave casa com 100% das chaves do `parser` da 1ª versão, que liga o item do PDF
  ao item do PNCP.
- `lances_parser`: 203,6 milhões de linhas, lidas em blocos de 2 milhões e agregadas por item × etapa: nº de lances
  válidos (`excluido = 0`, valor > 0), licitantes distintos, primeiro e último lance (segundos), melhor lance, melhor
  lance até 15 min após o primeiro lance da etapa aberta, nº de lances nos 15 minutos iniciais e nos 2 minutos finais da
  etapa. Linhas do mesmo item na fronteira de dois blocos são reunidas; itens em blocos não contíguos ficam marcados
  (`dup > 1`) e saem do P6.
- Banco só leitura; impressão digital igual à registrada pela 1ª versão, conferida antes e depois.

## X2 — Descrições detalhadas (`R/X2_extrair_descricoes_pdf.R`)

`extracao_parser.descricao_item` por `parser_rowid`. É o texto do item no relatório da compra, com as especificações
técnicas. Nenhum preço é lido.

## P1 — Estudo de eventos por UASG (C1) revisto (`R/P1_C1_diagnosticos.R`)

Os eventos, controles limpos, janela (W = 6), cmin, pesos de precisão (a, b) e o estimador pontual são os da 1ª versão
(objetos `c1_base.rds` e `c1_principal.rds`). O script confere que τ recalculado é idêntico ao da 1ª versão.

**Representação com controles explícitos** (`contrastes()`): para cada evento k, Δ da tratada e o vetor de Δ dos
controles C_k, exatamente os usados pelo motor (a média recalculada é conferida contra a do motor).

**A. Inferências lado a lado** (nenhuma é escolhida pelo p):
1. CR1 por CNPJ da tratada, t(G−1) — a da 1ª versão; trata a média dos controles como fixa.
2. Bootstrap de escores restrito por CNPJ da tratada (Webb, 9.999).
3. Função de influência (IF) com clusters = CNPJ de **todas** as unidades envolvidas. Como
   τ = Σ_k ω_k s_k (Δ_t(k) − m̄_k), o erro é linear nos desvios: tratada ε̂ = Δ_t − m̄_k − s_k τ̂ com peso ω_k s_k;
   controle ε̂ = Δ_c − m̄_k com peso −ω_k s_k / n_k. Somam-se as contribuições por CNPJ em todos os papéis e eventos
   (ψ_g) e V = G/(G−1) Σ ψ_g². Um CNPJ que é controle de vários eventos, ou tratado em um e controle em outro, entra com
   todas as contribuições no mesmo cluster.
4. Bootstrap conjunto: sorteiam-se CNPJs com reposição do conjunto união de tratadas e controles (G ≈ 1.100); em cada
   réplica, a média dos controles de cada evento é recalculada com as multiplicidades dos CNPJs de controle, o evento
   entra com a multiplicidade do CNPJ da tratada, e eventos com menos de 5 controles distintos sorteados saem. Pesos
   (a, b) fixos. 4.999 réplicas; IC percentil; p centrado.
5. Aleatorização (placebo no espaço da 1ª versão, nova semente, 5.000 sorteios).
6. CR1 e IF com cluster = UASG (perspectiva de desenho de Abadie et al. 2023: a decisão é da unidade; o CNPJ é um
   agrupamento mais conservador).
São reportados τ_AF (principal), τ_in (adoções, efeito do AF) e τ_out (abandonos, sinal invertido = efeito do AF).

**B. Reutilização de controles:** matriz longa evento × controle (UASG e CNPJ), eventos por CNPJ de controle, CNPJs nos
dois papéis, pares de eventos com CNPJ de controle comum e, entre esses, com janelas sobrepostas (< 12 meses).

**C. Falsificações como diagnósticos.** F1 (trimestre −2 contra −1), F3 (índice do estimado eR), F4 (evento fictício 12
meses antes), cada um com as inferências de A, mais:
- efeito mínimo detectável a 80%/5% = (z_0,975 + z_0,80) × o maior EP entre CR1, IF e bootstrap conjunto;
- TOST com margem de ±5 lp (fixada antes; é a ordem de grandeza das associações entre unidades), EP do bootstrap
  conjunto;
- menor margem de equivalência rejeitável a 5% = |est| + z_0,95 × EP.
Nenhum resultado é classificado como "passa" ou "falha". A antiga F2 vira o estimando **assimetria** = τ_in − τ_out (ambos
como efeito do AF), com o bootstrap conjunto dos dois. Desfechos placebo (ln nº de itens, SRP, exclusiva, sigilo,
quantidade, mix, parcela médica) com IF e Holm.

**D. Roth (2022).** Tendência linear relativa δ_ℓ = γ(ℓ+1), ℓ em trimestres, base ℓ = −1. Então E[F1] = −γ e o viés de τ
(meias janelas de 6 meses) é 2γ. Com a covariância conjunta de (F1, τ) do bootstrap conjunto:
poder(γ) = P(|F1/EP| > 1,96); viés condicional a não rejeitar = 2γ + [Cov(F1, τ)/Var(F1)]·(E[F1 | não rejeita] + γ),
com a média da normal truncada. Reportam-se γ com 50% e 80% de poder e os vieses correspondentes.

**E. HonestDiD** (Rambachan e Roth 2023): perfis por trimestre (base −1) em W = 6 (ℓ = −2, 0, 1; 1 período pré) e
W = 12 (ℓ = −4, −3, −2, 0, 1, 2, 3), com a covariância do bootstrap conjunto de todos os ℓ; alvo = média dos efeitos
pós. Δ^RM com M̄ ∈ {0; 0,25; 0,5; 1; 1,5; 2} e Δ^SD com M ∈ {0, 1, 2, 4, 8}. Em W = 6, com um único período pré, Δ^RM
compara as violações pós com a única variação pré observada; Δ^SD com M = 0 é a extrapolação linear.

**F. BJS com a incerteza da imputação:** o procedimento inteiro da 1ª versão (modelo 100·ln P = α_g + γ_{produto,
trimestre} nos não tratados; imputação das pós-janelas em células com ≥ 3 não tratados; agregação com sinal e pesos de
precisão) é repetido em réplicas de bootstrap de CNPJs, com as multiplicidades como pesos na reestimação. Até 199
réplicas ou 60 minutos.

**G. Wald:** τ dividido pela variação média da parcela AF (com sinal). É reescala, não variável instrumental: só é efeito
por 100 p.p. de AF sob exclusão (a troca afeta o preço apenas pela parcela AF) e monotonicidade.

**H. Calibração com eventos fictícios.** Em cada réplica (200), para cada evento real (mês, sentido, esfera), sorteia-se
uma UASG que **não** trocou e que seria elegível como controle naquele mês (estável no modo de partida, ≥ 2 compras com
índice em cada meia janela, sem evento próprio próximo). O conjunto de pseudo-eventos é estimado com os mesmos controles e
pesos, e a taxa de rejeição a 5% de cada método (CR1, escores, IF, bootstrap conjunto) mede a calibração em dados com a
mesma estrutura de reutilização e sobreposição, com efeito verdadeiro zero.

**I. DiD sintético** da 1ª versão refeito com o solver exato (`R/00_sdid_v2.R`), ao lado do Frank–Wolfe original.

## P2 — Validação da inferência nos painéis (`R/P2_validacao_inferencia.R`)

Especificações: A2 principal e A5 E3 (cesta).
1. **WCR clássico com reestimação:** sob β = 0, ajusta-se o modelo restrito (sem AF), y* = ŷ_r + v_g û_r com pesos de
   Webb por CNPJ, e o modelo completo, com todos os efeitos fixos, é reestimado em cada réplica (B = 399, várias
   variáveis dependentes por chamada do `fixest`). Estatística t com CR1. Comparado ao CR1 e ao bootstrap de escores da 1ª
   versão (B = 9.999).
2. **Placebos nos dados reais** (300 réplicas por desenho e especificação; o y real é mantido e o tratamento é falso):
   - D1 "propensão": as parcelas AF dos CNPJs são permutadas entre CNPJs, e cada compra do CNPJ vira AF* com essa
     probabilidade. Mantém tamanhos desiguais, efeitos fixos não aninhados e a concentração.
   - D2 "adoção": cada CNPJ, com probabilidade 0,3, recebe um mês de adoção sorteado no seu período ativo; AF* = 1 nas
     compras posteriores. Gera correlação serial dentro do órgão.
   Em cada réplica: CR1 e bootstrap de escores (B = 399) e o G* da réplica. Taxa de rejeição a 5%, total e por faixa de G*.

## P3 — Validação do dCDH e do DiD sintético (`R/P3_validacao_dcdh_sdid.R`)

As funções testadas são cópias literais das da 1ª versão.
1. **dCDH × Callaway–Sant'Anna:** com adoção absorvente escalonada, grupo nunca tratado, painel balanceado e pesos
   iguais, o DID_ℓ com controles que ainda não trocaram coincide algebricamente com o ATT dinâmico de Callaway–Sant'Anna
   com controles not-yet-treated e período-base universal (g − 1), e = ℓ − 1. 50 painéis simulados (300 unidades,
   10 períodos, efeitos dinâmicos heterogêneos por coorte).
2. **Tratamento reversível:** 300 unidades, 10 períodos, 40% começam em AF; metade troca em F ∈ {3..8} e depois volta
   com probabilidade 0,2 por período. Efeito estático τ = 3. O estimando de cada DID_ℓ é calculado no mesmo painel sem
   ruído. 200 réplicas com tendências paralelas e 200 com tendência diferencial dos trocadores (0,4 por período); viés,
   DP e cobertura do IC percentil (bootstrap de clusters, B = 199).
3. **Solver:** 100 problemas aleatórios do mesmo objetivo penalizado no simplex; Frank–Wolfe com o padrão da 1ª versão
   (5.000 iterações, tolerância 1e−10) e com 20.000 iterações × `quadprog::solve.QP`.
4. **Monte Carlo com fatores:** 40 controles; a tratada tem carga fatorial atípica (2,5); efeito verdadeiro 0;
   2 + 2 e 4 + 4 períodos; viés e REQM do DiD sintético (Frank–Wolfe e exato) e do DiD simples.

## P4 — Homogeneidade da cesta (`R/P4_cesta_auditoria.R`)

1. Distribuição da parcela da descrição resumida dominante por família (mostra que a regra da classe A é quase
   automática quando a descrição é o nome do PDM).
2. Descrição detalhada do PDF (X2), normalizada (maiúsculas, sem acentos). **Assinatura técnica** = conjunto ordenado das
   especificações numéricas com unidade (MG, MCG, G, KG, ML, L, CM, MM, M, UI, %, W, V, mAh, GB, folhas, unidades,
   cápsulas, comprimidos...). Por família com ≥ 10 itens descritos: parcela da assinatura modal, nº de assinaturas,
   Jaccard médio dos tokens (até 200 pares entre até 60 itens sorteados). Regra fixada antes: homogênea se parcela modal
   ≥ 0,8 e Jaccard ≥ 0,5; sensibilidades 0,6/0,4 e 0,9/0,6. Nenhum preço ou modo é lido nesta etapa.
3. Sensibilidade da associação (usa preço; diagnóstico): 100·ln P ~ AF + ln q com UASG + produto × trimestre, na
   amostra com descrição PDF, com produto = família (v1) e produto = família × assinatura; só famílias homogêneas; e com
   UASG × produto. Cobertura da descrição PDF por modo (a cobertura difere entre modos).
4. Amostra cega para auditoria externa: 150 famílias (50 por tercil da parcela modal), até 5 itens cada, com as duas
   descrições, unidade, quantidade e link do edital no PNCP; sem preço nem modo; colunas para o revisor.

## P5 — Endogeneidade da troca (`R/P5_endogeneidade_troca.R`)

1. **Risco de troca** (UASG × mês, 2023-05 a 2026-03): população estável em A (AF ≤ 10% nos 6 meses anteriores, ≥ 5
   compras) para adoção; estável em AF (≥ 90%) para abandono. y = 100·1[evento detectado no mês]. Regressores em
   [m−6, m−1]: índice e (por 10 lp), variação do índice entre os trimestres −2 e −1 ("dip"), eR, mix, ln nº de compras.
   MLP com efeitos fixos de mês e esfera; com efeito fixo de UASG; CR1 por CNPJ.
2. **Coordenação:** parcela dos eventos com outra UASG do mesmo CNPJ com evento no mesmo sentido a ≤ 2 meses, contra
   1.000 permutações dos meses dentro do CNPJ. Concentração no calendário (qui-quadrado contra uniforme).
3. **Efeito comprador** (Best, Hjort e Szakonyi 2023): θ_u = média do índice e nos itens em modo A de 2023 (UASGs com
   ≥ 20 itens), com encolhimento de Bayes empírico; confiabilidade por divisão aleatória dos itens. Regressões: parcela AF
   de 2024–2026 em θ_u; associação AF × preço entre unidades em 2024–2026 sem e com θ_u, e com efeito fixo de UASG.

## P6 — Duração aleatória da etapa aberta (`R/P6_duracao_aleatoria.R`)

Ver o cabeçalho do script. É estudo de viabilidade: o instante de encerramento não está no banco; L = (último − primeiro
lance da etapa aberta) − 15 min é limite inferior do componente aleatório. Critérios de viabilidade: L ~ uniforme em
[0, 10] (KS) nos itens ativos até o fim e balanço (L não explicado por características anteriores ao minuto 15). A
dose–resposta só é lida se ambos forem satisfatórios.

## P7 — Heterogeneidade formal (`R/P7_heterogeneidade_formal.R`)

Modelos M3 separados por subgrupo (modo, esfera, tercil de quantidade, ano), por FWL. Escores por CNPJ
s_jc = Σ x̃ ê / Σ x̃²; covariância entre subgrupos V = G/(G−1) Σ_c s_c s_c' com G = CNPJs da união. Wald de igualdade
(χ² e F com G−1) e diferenças para o primeiro nível com Holm. A6: D1, D2; A7: D1, D2, V1. Sem o ln do valor da compra em
D1 e V1 (que dependem do estimado), como na escada principal da 1ª versão.

## P8 — A1 com a referência recalculada (`R/P8_A1_bootstrap_referencia.R`)

Pares (célula produto × mês × UF, CNPJ alvo, compra doadora de outro CNPJ). Na réplica, cada CNPJ sorteado entra com
multiplicidade m; M é a mediana do vetor replicado (a média dos dois centrais quando o total é par, como `median()`), com
≥ 5 compras e ≥ 2 CNPJs doadores sorteados. A mediana com m = 1 é conferida contra a `mediana_sem()` da 1ª versão
(diferença máxima 0). Δ padronizado com os estratos que têm os dois modos na réplica, itens ponderados por m. B = 499.

## P9 — Fornecedores e redes (`R/P9_fornecedores_redes.R`)

Ver o cabeçalho do script. Pontos de método:
- **Incumbente licitante:** a empresa deu lance na mesma UASG em compra aberta 1 a 365 dias antes.
- **Incumbente vencedor:** a empresa venceu item homologado na mesma UASG 1 a 365 dias antes (vencedores do
  Compras.gov.br).
- **Composição em torno das trocas:** mesmos eventos, controles e pesos do C1; desfechos por compra com
  `contrastes()`; desfechos de janela (HHI das vitórias; Jaccard dos licitantes) com contrastes próprios (≥ 5 controles
  com o desfecho). Inferência IF e bootstrap conjunto (1.999).
- **Indicadores de coordenação:** amostra de 300 mil itens (150 mil A, 150 mil AF) com 2 a 20 licitantes; pares com ≥ 10
  itens comuns; lift = itens comuns / Σ_mercado (n_a n_b / N_m), mercado = UF × classe; vitórias do par e alternância
  = min(vitórias)/soma. Sinal de atenção: lift ≥ 5, ≥ 80% das vitórias com o par e alternância ≥ 0,2. Os pares são
  anonimizados nas saídas. Não é prova de conluio; é uma triagem que exigiria investigação.
- **Viés pós-tratamento:** nenhuma dessas variáveis entra como controle na estimação do efeito do modo.
