# Resposta ao parecer externo (16/12/2026) — o que muda na 2ª versão

Esta nota registra, item a item, como cada ponto do parecer foi tratado. Os números de cada análise estão em
`relatorio_v2.md` e em `resultados/`. A 1ª versão (`D:\nova analise\`) não foi alterada. A 2ª versão lê os arquivos de
trabalho da 1ª **só para leitura** (mesma extração do mesmo banco, com a impressão digital conferida) e faz duas leituras
novas do banco (X1: lances e licitantes; X2: descrições detalhadas dos PDFs).

## Princípio de leitura da 2ª versão

O objetivo é estimar e descrever, não confirmar ou refutar uma hipótese. Por isso:

- **Sem regra binária de causalidade.** A 1ª versão autorizava a leitura causal se F1–F4 tivessem p ≥ 0,10 (com o maior p
  entre CR1 e bootstrap) e o efeito tivesse p < 0,05. Essa regra foi **eliminada** (Roth 2022). Não rejeitar uma
  pré-tendência não demonstra paralelismo; um teste de pouco poder "passa" com facilidade, e escolher o maior p facilita
  ainda mais.
- **Todos os intervalos, lado a lado.** Para cada estimando principal são apresentadas cinco inferências (CR1 por CNPJ da
  tratada; bootstrap de escores; função de influência com tratadas e controles; bootstrap conjunto de CNPJs;
  aleatorização), sem escolher a mais favorável. A conclusão é formulada como **faixa de efeitos compatíveis**, e as
  hipóteses de identificação são explicitadas.
- **Placebos como diagnósticos de compatibilidade**, com IC, efeito mínimo detectável, teste de equivalência (TOST) e a
  menor margem de equivalência rejeitável a 5%.
- **Sensibilidade a violações** (Rambachan e Roth 2023) na janela principal, não só na secundária.
- **Composição e mecanismos separados do efeito total.** Variáveis que podem ser consequência do modo (participantes,
  vencedor) não entram como controles.

## Item a item

| Parecer | Tratamento na 2ª versão | Onde |
|---|---|---|
| §1 reconhecimentos (seleção de eventos pelo modo, pesos nos placebos, cesta sem preço, FHK com 5 termos, C2 reversível, C6 absorvente, bootstrap documentado) | Mantidos. O C6 passa a descrever explicitamente o estimando: efeito da **primeira exposição** ao AF (intenção de tratar), não do uso contínuo | `relatorio_v2.md` §C6 |
| §2 regra de aprovação das falsificações | Eliminada. F1, F3, F4 com IC (3 métodos), MDE, TOST (±5 lp) e menor margem de equivalência; poder do pré-teste e viés condicional (Roth 2022) | P1 (C, D) |
| §3 dependência entre eventos e controles reutilizados | Matriz evento × controle e resumos; variância pela função de influência com clusters = CNPJ de tratadas **e** controles; bootstrap conjunto que reamostra CNPJs e recalcula os contrastes; calibração com eventos fictícios | P1 (A, B, H); `R/00_c1_dependencia.R` |
| §4 F2 (simetria) | Deixa de ser teste de validade; vira o estimando "assimetria adoção × abandono", com τ_in e τ_out reportados como efeitos próprios | P1 (A, C) |
| §4 Wald | Reportado só como reescala, com o primeiro estágio e as hipóteses (exclusão, monotonicidade); não é VI | P1 (G) |
| §4 BJS sem a incerteza da imputação | Bootstrap de CNPJs que reestima o modelo de imputação em cada réplica | P1 (F) |
| §4 HonestDiD só em W = 12 | Também em W = 6 (perfil ℓ = −2, 0, 1), Δ^RM e Δ^SD, covariância do bootstrap conjunto | P1 (E) |
| §4 dCDH próprio | Comparado com implementação independente (`did`, Callaway–Sant'Anna) no caso em que coincidem algebricamente; viés e cobertura com tratamento reversível e efeito conhecido | P3 (1, 2) |
| DiD sintético próprio (§5) | Solver comparado com programação quadrática exata; Monte Carlo com fatores; DiD sintético real refeito com o solver exato | P3 (3, 4); P1 (I) |
| §4 A6 instrumento | O IV leave-out é rebaixado a descrição: a restrição de exclusão não é defensável (práticas institucionais comuns à UASG). Não entra em nenhuma conclusão | `desvios_v2.md` |
| §4 D4 homogeneidade | Diagnóstico da regra (quase automática com descrição = PDM); auditoria pela descrição detalhada do PDF (assinatura técnica, Jaccard); sensibilidade com produto = família × assinatura; amostra cega para auditoria externa. A expressão "tecnicamente homogênea" deixa de ser usada | P4; X2 |
| §4 A1 referência fixa no bootstrap | Bootstrap com a mediana de referência recalculada em cada réplica, comparado com o de referência fixa | P8 |
| §4 A6/A7 heterogeneidade sem teste formal | Covariância entre subgrupos pelos escores por cluster; Wald de igualdade e diferenças com Holm | P7 |
| §5 bootstrap e G* | WCR clássico com reestimação completa nos dados reais (A2, A5) comparado ao bootstrap de escores; placebos nos dados reais (atribuição aleatória do AF preservando tamanhos, concentração e correlação serial) com taxas de rejeição por faixa de G*. G* ≥ 20 deixa de ser critério único de robustez | P2 |
| §6 registro de desvios e natureza do plano | O plano da 1ª versão foi escrito no dia da execução, reaproveitando definições anteriores: é um **protocolo interno**, não um pré-registro externo. As decisões tomadas depois de ver resultados estão listadas em `desvios_v2.md` | `01_plano_v2.md`, `desvios_v2.md` |
| §7 sinal no D3 | Confirmado e corrigido: com Δ = 100·[ln(após) − ln(aberta)], o coeficiente −5,1 de ln(licitantes) significa **queda maior** na etapa fechada com mais licitantes. O mesmo erro valia para o sigilo (+3,1 = queda **menor**), e foi corrigido também | `desvios_v2.md`; `relatorio_v2.md` §D3 |
| §8.4 endogeneidade da troca | Risco de troca em função da trajetória de preços (Ashenfelter dip), coordenação dentro do órgão, calendário, efeito comprador (Best, Hjort e Szakonyi 2023) | P5 |
| §8.5 novas fontes de identificação | Estudo de viabilidade do encerramento aleatório da etapa aberta do AF com os horários dos lances (X1) | P6 |
| Pedido do usuário: painel comprador–fornecedor e redes | Composição dos participantes em torno das trocas, incumbência, indicadores de coordenação (Conley e Decarolis 2016), sempre separados do efeito total | P9 |

## O que não foi possível fazer (e por quê)

- **Auditoria externa da cesta:** depende de revisores humanos. A 2ª versão entrega a amostra cega pronta
  (`resultados/P4_cesta_auditoria/4_amostra_auditoria_externa_cega.csv`).
- **Execução contratual (Decarolis 2014):** o banco não tem contratos nem aditivos; o preço analisado é o de
  adjudicação/homologação. Fica como limitação.
- **Modelo estrutural de leilão (Athey e Haile 2002):** os lances estão disponíveis (X1), mas um modelo estrutural com
  valores privados/afiliados e entrada exige outro projeto; fica como próximo passo.
- **Reprodução por outro pesquisador e pré-registro externo:** fora do alcance desta execução; scripts, logs e saídas
  intermediárias estão na pasta para permitir a reprodução.
- **Documentação dos processos institucionais da troca** (atas, normas internas): fora do banco. O P5 mede o que o banco
  permite.
