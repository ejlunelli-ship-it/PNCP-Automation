# Desvios, correções e decisões da 2ª versão

## Natureza das decisões

Tudo nesta versão foi decidido **depois** de conhecer os resultados da 1ª versão e o parecer. As mudanças respondem a
problemas de método apontados (ou encontrados na revisão), não ao sinal das estimativas; os estimadores pontuais, eventos,
controles, pesos e amostras da 1ª versão não foram alterados. Ainda assim, nenhuma análise desta versão tem valor
confirmatório.

## Erros da 1ª versão encontrados na revisão

1. **D3, sinal dos coeficientes (apontado pelo parecer, §7).** A regressão usa Δ = 100·[ln(após) − ln(aberta)], que é
   negativa quando a etapa fechada reduz o preço. O relatório da 1ª versão leu o coeficiente de ln(licitantes) (−5,1) como
   "reduz o ganho da fechada". O correto é o inverso: mais licitantes vêm com **queda proporcional maior** entre a etapa
   aberta e a fechada (associação). O mesmo erro valia para o sigilo, que o parecer não apontou: +3,1 significa queda
   proporcional **menor** com orçamento sigiloso, e não "ganho maior". Outras medidas do sigilo divergem: o teste de
   grupos do próprio D3, no ganho em p.p. do estimado e ajustado por licitantes, dá +0,3 (p = 0,48); o bloco K do A6 (M3,
   com efeitos fixos) dá +1,3 p.p. A leitura correta é que o sinal depende da especificação.
2. **A6/A7, bloco I da 1ª versão:** a heterogeneidade incluía o ln do valor estimado da compra como controle também em
   D1, que depende do estimado. Isso contraria a regra da escada principal. No P7 o controle sai de D1 e V1.
3. **DiD sintético (C1c), solver:** o Frank–Wolfe da 1ª versão (5.000 iterações) nem sempre chega ao ótimo do problema
   de pesos (P3, item 3). O efeito no resultado real é medido no P1-I com o solver exato.
4. **Relatório da 1ª versão, A6 IV:** o IV leave-out (parcela sigilosa das outras compras da UASG no ano) foi apresentado
   como abordagem adicional. A restrição de exclusão não é defensável, porque práticas da UASG afetam o preço por outros
   canais. Na 2ª versão o IV não entra em nenhuma conclusão.
5. **Relatório da 1ª versão, rótulo "falsificações passam":** substituído por diagnósticos com IC, poder e equivalência.
6. **Quadro síntese da 1ª versão, C5:** os valores do desfecho ln(licitantes) estavam em unidades de ln (0,034), mas
   rotulados como lp. Registrado aqui; o relatório da 1ª versão já os convertia (+3,4 lp).
7. **Quadro síntese da 1ª versão, C3:** os rótulos não distinguiam os níveis S1 e cesta inteira (completados no artefato
   do quadro).

## Decisões novas

- **Margem de equivalência de ±5 lp** (TOST): é a ordem de grandeza das associações entre unidades (−4,5 a −8,6 lp). É
  uma escolha; a menor margem rejeitável é reportada para quem preferir outra.
- **Regra da auditoria da cesta** (parcela modal ≥ 0,8 e Jaccard ≥ 0,5, com sensibilidades): escolha do analista, fixada
  antes da execução completa, sem leitura de preço.
- **Itens "ativos até o fim" no P6** (≥ 10 lances nos 15 primeiros minutos e ≥ 3 nos 2 minutos finais): critério de
  viabilidade, sem leitura do desfecho.
- **Sinal de atenção no P9** (lift ≥ 5; ≥ 80% das vitórias; alternância ≥ 0,2): triagem descritiva; outras regras
  dariam outras contagens.
- **Número de réplicas:** bootstrap conjunto 4.999; WCR clássico 399 (cada réplica reestima o modelo inteiro); placebos
  300 por desenho; eventos fictícios 200; BJS até 199 réplicas ou 60 min; A1 com referência recalculada 499. Limites
  impostos pelo tempo de execução numa máquina de 8 GB.
- **Arquivos de trabalho da 1ª versão** reutilizados (mesmo banco, mesma extração). A regra "do zero" do pedido da 1ª
  versão referia-se aos estudos anteriores à 1ª versão; a 2ª versão é uma revisão da 1ª.

## Decisões e ocorrências durante a execução (17/12/2026)

- **Execução interrompida por memória e retomada.** Na 1ª tentativa (16/12), X1-lances, P2 e P3 foram encerrados
  pelo sistema por falta de memória. Na retomada, cada módulo rodou sozinho, num processo fora da sessão do
  Claude Code. Nenhum código de estimação mudou: P2 e P3 foram reexecutados do início, com as mesmas sementes.
- **X1, leitura dos lances:** blocos de 1 milhão de linhas (eram 2 milhões), com os agregados gravados em disco a cada
  20 blocos (`trabalho/lances_partes/`) e juntados no fim. O resultado não depende do tamanho do bloco, porque o
  último item de cada bloco passa ao seguinte. A conferência deu 0 itens divididos entre blocos.
- **P2b (novo, decidido depois de ver o P2):** os placebos com dados reais rejeitam 10–20% a 5% nominal. Por isso as
  estatísticas observadas de A2 e A5 também são calibradas pela distribuição dos placebos
  (`R/P2b_calibracao_placebo.R`). Essa análise é posterior ao resultado e deve ser lida assim.
- **P4, estratos da amostra de auditoria:** a 1ª execução falhou porque os tercis de `parcela_modal` não eram únicos
  (a maioria das famílias tem parcela 1). A correção forma os tercis pela posição, com empates desfeitos por sorteio de
  semente fixa (`SEMENTE + 3`). Afeta só a amostra para revisão externa, não as estimativas.
- **P6, identificação pela duração aleatória: descartada.** Os dados não registram o momento do encerramento da etapa
  aberta, só o último lance. A medida L = duração observada − 15 min não é uniforme em [0, 10] (KS D = 0,28): 29%
  dos itens ativos têm L < 0, e L é previsto pelas características do item até 15 min (F = 1.240). A dose-resposta
  vira associação descritiva, sem leitura causal.
- **P9, erro de programação corrigido:** a 1ª execução parou ao calcular a co-participação esperada. Na junção
  `x[i, on = .(fid = a)]`, o data.table devolve a coluna com o nome de `x`, e a coluna `a` se perdia. A correção usa
  `merge` explícito. A parte A (composição) é a mesma nas duas execuções.
- **Sinal de atenção do P9 e preço:** os itens com par sinalizado têm preço relativo **menor** (−10 lp com efeito fixo
  de UASG). O resultado é registrado como veio, sem reformular a regra de triagem depois de vê-lo.
