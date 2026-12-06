# Protocolo: número de licitantes no estudo A × AF (aprovado em 06/12/2026)

**Status: APROVADO pelo usuário em 06/12/2026 (P1 confirmatório, P2 descritivo; limiares do gate fixados como propostos:
≥ 90 eventos, ≥ 45 CNPJs, ≥ 15 CNPJs efetivos, com `cmin = 2`).** Commitado **antes** de qualquer estimativa com
licitantes. A §0 traz a medição vigente (com 2023); as §§ 1 a 10 mantêm o texto da proposta de 05/12 e, onde os números
diferem, vale a §0. **Desvios da ordem da §9, por decisão do usuário ("fixe os limiares e commite o protocolo. Depois, a estimação
pode começar"):** (i) a conferência manual de 30 PDFs por modo (§7) não foi feita antes do commit e fica como limitação
a declarar (o usuário não a exigiu; a auditoria automática não achou diferença); (ii) o ajuste de pesos e o MDE de P1,
só com unidades estáveis, ocorrem **depois** deste commit e antes de olhar qualquer unidade que mudou de modo.
Até este commit só se mediu cobertura (quem tem PDF extraído): não se leu preço, desconto nem resultado dos eventos, e nenhum efeito foi estimado.

Contexto: os protocolos de 17 e 23/11 não controlam o número de licitantes, por dois motivos: o dado só existia para AF e FA,
e o número é posterior ao modo (mediador; parecer de 23/11, §3.5). O Aberto 2.1.0 (28 meses, 2024-01 a 2026-04) tirou o
primeiro motivo. O segundo continua valendo, e é ele que define o uso proposto abaixo.

## 0. Remedição com 2023-04 a 2023-12 extraídos (06/12/2026)

O usuário aprovou P1 (confirmatório) e P2 (descritivo) e autorizou a extração do Aberto de 2023-04 a 2023-12
(parser 2.1.0, 157.876 PDFs, concluída em ~4h30 em 06/12/2026; `D:\extracao_aberto_2.1.0\FIM_2023`). Os scripts
foram rodados de novo sem alteração; as saídas anteriores ficam em `antes_2023/`. As seções 1 a 10 abaixo
descrevem a medição **anterior** à extração; onde diferem, vale esta seção. Os limiares do gate (≥ 90 eventos,
≥ 45 CNPJs, ≥ 15 efetivos) não foram comentados pelo usuário: seguem como proposta.

| Medida | Antes | Depois |
|---|---|---|
| Matching anual principal, cobertura lado A | 78,6% | **88,6%** (lado AF 92,4%, inalterado) |
| Matching anual principal, estratos com licitantes nos dois lados | 9.222 de 12.038 (77%) | **10.553 de 12.038 (88%)**, 35 órgãos, 4,0 órgãos efetivos |
| Matching anual simples, cobertura lado A | 75% | **86,5%** (AF 91,2%) |
| Matching mensal (estratos com licitantes nos dois lados) | 62–68 | 62–68 (sem mudança: não há 2023 no mensal) |
| Eventos com ≥ 2 compras cobertas por meia janela (cmin = 2) | 106 de 152 | **120 de 152** |
| CNPJs nesses eventos / efetivos | 54 / 18,2 | **60 / 18,7** |
| Por tipo (cmin = 2) | A→AF 48, AF→A 58 | A→AF 59, AF→A 61 (CNPJs efetivos 20,4 e 13,8) |
| Compras cobertas nas janelas | 80,4% | 83,0% (A→AF 79,3%; AF→A 85,5%) |
| `quantidade_fornecedores` = `quantidade_licitantes` no Aberto | 100% de 42.381 | 100% de 48.687 itens |

- **Gate de P1:** com 2023, 120 eventos, 60 CNPJs e 18,7 efetivos passam os três limiares propostos. O recorte AF→A
  isolado tem 13,8 CNPJs efetivos (< 15): se a análise separar os dois sentidos, esse sentido fica abaixo do limiar.
- **Os 12 eventos de 2023** (6 A→AF e 6 AF→A) ficam todos cobertos em cmin = 2.
- **P2 continua descritivo:** 4,0 órgãos efetivos (era 4,1); a extração recupera itens, não diversidade de órgãos.
- **Falta restante no lado A (anual principal, 11,4%):** concentra-se em 2024 (81,1% de cobertura, contra 95,6% em 2025 e 87,4% em 2023);
  a causa não foi reinvestigada: conferir `causas_faltantes_A_anual_principal.csv` antes de tratar como ignorável.
- **Controles:** a amostra de 1.500 compras por modo e ano cobre só 2024–2026 (a curva nunca incluiu 2023); sem
  mudança: 80–87% cobertas, sem assimetria entre os modos.
- **Pré-requisito 1 da seção 6 está cumprido.** Seguem abertos: as 2.159 compras sem linha no registro, os zips sem
  termos e a integridade do banco de 85 GB (`integrity_check` não rodado).
- Nada foi estimado; nenhum preço ou desfecho foi lido. O protocolo ainda não foi commitado.

## 1. Cobertura medida

Fonte: `D:\aberto_parser-2.1.0.db` (lado A) e `D:\aberto-fechado_parser-1.9.1.db` (lado AF), em `mode=ro&immutable=1`;
tamanho e mtime idênticos antes e depois. Ligação por `idCompra` (UASG sem zero à esquerda, como nos bancos) + item.
Item "com licitantes" = `status_extracao = 'OK'` e `quantidade_fornecedores > 0`. O lado AF reproduz exatamente a medição de
23/11 (92,4% no anual principal), o que valida a ligação. Scripts e tabelas nesta pasta.

### 1.1 Matching (estratos de 13 e 17/11, reconstruídos)

| Matching | Itens A com lic. | Itens AF com lic. | Estratos com lic. nos dois lados | Órgãos | Órgãos efetivos (itens) | Maior órgão |
|---|---:|---:|---:|---:|---:|---:|
| Mensal, desconto | 12,0% | 8,9% | 68 de 577 | 15 de 19 | 5,9 (era 1,2) | 33% (era 89%) |
| Mensal, preço | 11,0% | 8,5% | 62 de 558 | 15 de 19 | 6,2 (era 1,2) | 30% (era 90%) |
| Anual principal | 78,6% | 92,4% | 9.222 de 12.038 (77%) | 34 de 45 | 4,1 (era 3,9) | 37% (era 36%) |
| Anual simples | 75,3% | 91,2% | 11.990 de 15.730 (76%) | 62 de 78 | 4,8 (era 4,8) | 36% (era 36%) |

Leitura: o anual é viável com licitantes; o mensal tem amostra de 62 a 68 estratos e não serve para inferência (a concentração
cai porque sobra pouco, não porque melhora). Nenhum matching sai do limite de ~4 órgãos efetivos do anual: licitantes não
resolve a falta de suporte, só a mantém.

### 1.2 Por que falta o item do lado A (anual principal, 20.823 itens)

| Causa | Itens | Recuperável? |
|---|---:|---|
| Com licitantes no banco | 16.376 (78,6%) | — |
| Compra baixada completa, **item fora do banco** | 2.263 | 2.081 são de 2023: os PDFs de 2023-04 a 2023-12 estão em `D:\PNCP_aberto\filtrados\` e **não foram extraídos** (a extração começou em 2024-01). Sim |
| Compra sem linha no registro de download | 2.159 | Em parte: 1.534 são de 2024 e 284 de 2023. Investigar por que não entraram no universo baixado |
| Compra baixada, mas o zip não traz o termo do item (compra tem outros itens no banco) | 181 em 2024+ (nos matchings mensais: 626) | Não pelo download; tratar como perda e diagnosticar |
| No banco sem licitantes válidos | 25 | Não |

Cobertura do lado A por ano de abertura (anual principal): 2023 = 0%; 2024 = 81%; 2025 = 96%; 2026 = 95%. Isto é a defasagem
de extração, não um padrão do mercado. Ao incluir licitantes, a amostra perde 2023 inteiro; sem separar esse efeito, a
mudança do coeficiente seria confundida com mudança de período (ver §4, estimativa b).

### 1.3 Estudo de eventos (152 eventos do protocolo de 23/11; janela de 6 meses)

| | A → AF | AF → A | Total |
|---|---:|---:|---:|
| Eventos / CNPJs | 76 / 48 | 76 / 43 | 152 / 70 |
| Compras na janela | 1.463 | 2.208 | 3.671 |
| Compras com algum item com licitantes | 74,3% | 84,4% | 80,4% |
| Itens homologados com licitantes | 64,9% | 69,8% | 67,4% |
| Eventos com ≥ 2 compras cobertas em cada meia janela | 48 | 58 | **106** |
| CNPJs desses eventos / efetivos | 34 / 18,3 | 34 / 13,9 | 54 / 18,2 |
| Eventos de 2023 mantidos | 0 de 6 | 3 de 6 | 3 de 12 |

Com `cmin = 1`: 129 eventos e 61 CNPJs. Com `cmin = 3`: 85 eventos e 47 CNPJs. A perda de eventos de 2023 é a mesma
defasagem de extração.

**Cobertura dos controles** (amostra de 1.500 compras por modo e ano, todas as unidades com índice de preço; compras com
algum item com licitantes): A 79,8% (2024), 87,4% (2025), 82,9% (2026); AF 84,4%, 87,2%, 82,4%. Sem assimetria relevante entre
os modos, o que sustenta a comparação pré e pós nos controles. A amostra é aleatória por compra, não replica os controles
limpos de cada evento (a lista de controles por evento não está salva).

## 2. Hierarquia dos testes

| Id | Teste | Natureza | Motivo |
|---|---|---|---|
| P1 | Estudo de eventos com **entrada** (nº de licitantes) como desfecho | Confirmatório, pré-registrado | Licitantes é desfecho, não controle: evita o mau controle e responde se o AF muda a participação. 106 eventos e 18 CNPJs efetivos |
| P2 | Matching anual com licitantes, na amostra comum | Descritivo | ~4 órgãos efetivos: não sustenta inferência, só mostra quanto do contraste é competição observada |
| P3 | Mediação e limites de seleção | Exploratório | Interpretar P1 e P2, sem regra de decisão |
| — | Matching mensal; painel; cesta; risk-set | **Não refazer** | Cobertura (mensal) ou problema de identificação que licitantes não resolve |

## 3. P1: entrada no estudo de eventos

- **Hipótese.** H0: a troca de regime não muda a entrada, τ = 0. Bilateral, α = 5%. Sem direção prevista: a teoria admite
  mais entrada (menos informação sobre o teto) e menos (a fechada desestimula quem não espera ficar entre os melhores).
- **Estimador.** O mesmo de 23/11: DiD empilhado com controles limpos, τ_AF = média de s_k·DiD_k (s = +1 em A → AF, −1 em
  AF → A), janela de 6 meses, `cmin = 2` compras **cobertas** por meia janela, inferência por CNPJ (WCR, Webb, B = 9.999) e
  aleatorização (5.000 sorteios).
- **Desfecho principal.** Média de ln(licitantes) por compra (itens com licitantes > 0), média entre compras por meia janela.
  Em log-pontos (×100).
- **Pesos.** Os de 23/11 foram ajustados à variância do índice de preço. Para este desfecho, ajustar de novo `a` e `b`
  **só com unidades estáveis** (placebos), antes de olhar as unidades que mudaram, como em `poder.py`.
- **Controles limpos.** Mesmos critérios de 23/11 (mesma esfera, estáveis no modo de partida, sem evento em ±6 meses) e,
  além disso, ≥ 2 compras cobertas por meia janela. Reportar quantos controles cada evento perde.
- **Falsificação (todas com p ≥ 0,10 para a leitura causal).** F1 pré-tendência; F2 simetria (τ_in + τ_out = 0); F4 placebo no
  tempo. F3 (índice do estimado) não se aplica. Em seu lugar, o placebo "ln do nº de itens por compra" (sem relação com a
  cobertura).
- **Secundários (Holm na família).** Parcela de itens com 1 licitante; com ≤ 2; mediana de licitantes; nº máximo de licitantes.
- **Poder.** Calcular o efeito mínimo detectável com placebos das unidades estáveis antes de estimar; resultado nulo só
  exclui efeitos maiores que o MDE.
- **Leitura.** (a) F1, F2 e F4 passam e p < 0,05: o AF muda a entrada. (b) passam e p ≥ 0,05: sem evidência de mudança de
  entrada; o IC delimita. (c) algum falha: descritivo.
- **Gate de execução (aprovado em 06/12/2026).** Rodar só se, depois da extração de 2023 (§6), houver ≥ 90 eventos e ≥ 45 CNPJs com
  `cmin = 2`, e ≥ 15 CNPJs efetivos. Hoje: 106, 54 e 18,2, e o gate é atendido. Os limiares são propostos por mim e
  precisam de aprovação.

## 4. P2: matching anual com licitantes (descritivo)

Quatro estimativas, mesmas definições de 17/11 (log P; efeitos fixos de estrato; EP por CNPJ), sempre reportadas juntas:

- **(a) Linha de base.** Amostra completa, sem licitantes. Deve reproduzir `resultados.json` de 17/11 (conferência exata).
- **(b) Amostra comum, sem licitantes.** Só estratos com ≥ 1 item com licitantes nos dois lados e só itens com licitantes.
  Isola o efeito de **mudar a amostra** (inclui perder 2023).
- **(c) Amostra comum, com licitantes.** Estrato exato acrescido da faixa de licitantes (1, 2, 3–5, 6–10, > 10).
- **(d) Amostra comum, com ln(licitantes)** linear como controle, com os mesmos efeitos fixos de (b).

A mudança atribuível a licitantes é **(b) − (c)** (e (b) − (d)), com IC por bootstrap de CNPJ que usa o mesmo sorteio nas duas
especificações. A diferença (a) − (b) mede seleção por cobertura e se reporta à parte. **Nenhuma** conclusão causal: com ~4
órgãos efetivos, vale a regra G* ≥ 20 já usada no projeto, e o teste fica descritivo. Variantes: sigilo 0 e 1 em separado,
como em 17/11.

## 5. P3: seleção por cobertura e mediação (exploratório)

- **Quem tem licitantes?** Comparar itens e compras com e sem licitantes: valor estimado, quantidade, SRP, sigilo, esfera,
  região, porte do órgão, tipo de produto. Reportar diferenças padronizadas por modo.
- **Reponderação.** IPW pela probabilidade de ter licitantes (por modo), como sensibilidade de P1 e P2.
- **Limites de Lee** para P1, se a cobertura mudar entre pré e pós (hoje: A cobre menos que AF; ver §1.3).
- **Mediação.** Decomposição em efeito total e efeito direto controlado (Acharya, Blackwell e Sen, 2016), só no anual e só
  descritiva: o efeito "direto" só é válido se nada confundir licitantes e preço.
- **Competição esperada pré-tratamento** (média de ln(licitantes) do produto na unidade em compras anteriores): controle
  legítimo (não é mediador), mas só se a cobertura de histórico for suficiente nos dois modos. **Não medida ainda**; medir
  antes de incluir.

## 6. Pré-requisitos de dados (nesta ordem)

1. **Extrair o Aberto de 2023-04 a 2023-12** (PDFs presentes, parser 2.1.0). Recupera ~2.080 itens A do anual principal e
   os eventos de 2023. Custo: nove meses. A extração de 28 meses levou cerca de 3 dias; estimar com 2023-04 antes de lançar.
2. **Investigar as 2.159 compras sem linha no registro** (anual principal): por que ficaram fora do universo baixado, e baixar
   as que couberem (lista em `aberto_licitantes_matching_20261123/compras_por_mes/`).
3. **Fechar as pendências do banco do Aberto** (docs/07, 05/12): integridade não confirmada (rodar `quick_check` numa cópia);
   26 itens "Aberto/Fechado" em 2025-06 (nenhum entrou nas amostras: o lado A dos matchings só tem "Aberto"); 76 itens de
   2024-05 com tabela de lances não reconhecida.
4. **Conferir à mão 30 PDFs por modo** (§7) antes de usar o número como desfecho comum aos dois modos. A auditoria automática não achou diferença.

## 7. Comparabilidade da contagem entre os modos

`quantidade_fornecedores` = número de propostas do item no termo de homologação, nos dois bancos. `quantidade_licitantes`
(só no Aberto 2.1.0) junta propostas e lances. Auditoria (`comparabilidade_contagem.py`, anual simples):

- **Aberto:** as duas contagens são iguais em **100%** dos 42.381 itens (nenhuma diferença). O parser não cria diferença
  entre propostas e lances.
- **Distribuição.** Média 7,10 (A) contra 7,09 (AF); mediana 6 nos dois; p95 = 18; itens com 1 licitante: 8,1% (A) e
  8,5% (AF). Amostras diferentes (estratos pareados, não os mesmos itens), então isto é consistência, não prova de mesma
  definição.
- **Limite.** A auditoria não compara os PDFs dos dois modos item a item (o Aberto tem uma etapa; o AF, duas). Recomendo
  conferir à mão uma amostra de 30 PDFs por modo antes de P1. A decisão de usar só `quantidade_fornecedores` em P1 fica.

## 8. O que não se faz

- Controlar licitantes no estudo de eventos ou no painel como variável de ajuste do preço.
- Refazer o matching mensal com licitantes (62 a 68 estratos).
- Substituir amostras sem declarar: toda comparação com e sem licitantes usa a **mesma** amostra.
- Acrescentar sensibilidades depois de ver os resultados sem marcá-las como exploratórias.

## 9. Execução e registro

- Pasta de saída nova, com data; bancos só em leitura, com conferência de tamanho e mtime.
- Ordem: §6 → conferência manual (§7) → pesos e MDE de P1 (só estáveis) → **commit do protocolo aprovado** → P1 → P2 → P3.
- Os números da §1 vêm dos scripts desta pasta: `cobertura_matching.py`, `causas_faltantes.py`, `cobertura_eventos.py`,
  `comparabilidade_contagem.py`, `comum.py`. Saídas: `cobertura_*.csv`, `causas_faltantes*.csv`, `comparabilidade_*.csv`,
  `itens_cobertura_matching.csv.gz`.

## 10. Decisões que dependem do usuário

1. Aprovar P1 como único teste confirmatório e P2 como descritivo.
2. Aprovar os limiares do gate de P1 (≥ 90 eventos, ≥ 45 CNPJs, ≥ 15 efetivos).
3. Autorizar a extração de 2023-04 a 2023-12 (ocupa a máquina por mais de um dia).
4. Decidir o que fazer com as 2.159 compras sem registro (baixar ou aceitar a perda).
