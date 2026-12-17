# Sensibilidade da construção do índice de preço homologado

**Data:** 24/11/2026. **Natureza:** robustez de mensuração exploratória, definida após conhecer os resultados anteriores. O limite temporal é a cobertura elegível da base e do desenho original, conforme a correção posterior do usuário. O corte em outubro de 2025 foi abandonado antes de aceitar as estimativas aqui relatadas. Nenhuma variante foi escolhida por significância.

## Fontes, desenho e reprodução

O código original está em `../testes_desenho_causal_20261123/`, o estudo de dispersão em `../robustez_dispersao_20261123/` e o HonestDiD anterior em `../honestdid_sensibilidade_20261124/`. Os intermediários efetivamente lidos são `dados/testes_desenho_causal/{itens,compras,unidades}.pkl` e `paineis.npz`, produzidos a partir de `../dados/pncp.db`. O banco e esses intermediários não foram alterados. A assinatura do banco, as versões e as sementes estão em `registro_execucao.json`.

O universo do desenho contém 315.386 compras que definem os regimes e 3.353.935 itens com preço positivo antes da cobertura externa. O código original restringe os itens com CATMAT a aberturas até março de 2026, por queda de cobertura posterior; compras de modo seguem até setembro de 2026. A janela de seis meses anterior e posterior ao evento, com pelo menos duas compras tratadas em cada metade e cinco controles limpos, resulta em 152 eventos até outubro de 2025. Assim, **outubro não foi imposto como corte dos dados**: é o último mês de evento com janela completa no suporte analítico original. Os preços de novembro de 2025 a março de 2026 já haviam sido usados em 29 desses eventos e não são validação independente intocada.

O índice A1 recalculado reproduziu exatamente a máscara original de 1.519.972 itens e diferiu do índice em cache no máximo em `1,30×10⁻¹³` na escala log. A amostra comum das 14 fórmulas coincide com ela: 1.519.972 itens, 106.051 compras, 152 eventos, 70 CNPJs e 24,71 órgãos efetivos sob os pesos de precisão. Os controles, contagens de compras por metade, pesos, janelas e eventos foram comparados evento a evento e são idênticos. O coeficiente A1 é −1,90815 log-pontos, IC95% WCR [−5,67109; +1,93255], p=0,32113, reproduzindo o resultado histórico arredondado de −1,91 lp. Ver [Tabela 2](tabelas/t2_reproducao.csv).

## Definições e inferência

A [Tabela 1](tabelas/t1_definicoes.csv) e [metodologia_referencias.md](metodologia_referencias.md) especificam as 14 fórmulas. Produto = CATMAT × unidade normalizada, no trimestre de abertura. Todos os itens da UASG focal são excluídos antes de qualquer cálculo, inclusive dos pontos de corte da apara. São exigidos cinco itens positivos e três outras UASGs. A4 e A5 retiram `floor(0,1n)` preços de cada cauda depois dessa exclusão; para 5 a 9 itens não há apara. A1 é geométrica entre itens. B2 é geométrica entre UASGs das médias aritméticas internas, correspondente à variante G anterior quanto à fórmula, mas com cobertura mínima de cinco itens. B5 é geométrica dentro e entre UASGs.

O desfecho por item é `log(P)−log(R)`; cada compra recebe a média simples dos índices dos seus itens, e as compras recebem peso igual dentro de cada meia janela da UASG. O DiD de um evento subtrai a média dos controles limpos da mesma esfera. Os eventos são combinados com o peso de precisão original `1/(a+b h)`, com `a,b` fixados por `poder.json`. Os coeficientes e diferenças são expressos em **100 vezes o logaritmo**, os log-pontos do estudo anterior. A inferência principal usa cluster por CNPJ e WCR Webb com 9.999 repetições; os IC95% são invertidos. Cada diferença é estimada no mesmo evento, com o mesmo peso e cluster, e os 13 valores-p pareados recebem ajuste de Holm. Itens não são tratados como observações inferenciais independentes.

## Tabela 3 — 14 referências, amostra e pesos idênticos

| Referência | Coeficiente (lp) | IC95% WCR (lp) | p nominal |
|---|---:|---:|---:|
| A1 | −1,91 | [−5,67; +1,93] | 0,321 |
| A2 | −5,08 | [−12,31; +1,88] | 0,149 |
| A3 | −2,74 | [−6,34; +1,02] | 0,141 |
| A4 | −4,29 | [−9,35; +0,93] | 0,102 |
| A5 | −1,97 | [−5,59; +1,75] | 0,292 |
| B1 | −4,78 | [−12,35; +2,46] | 0,198 |
| B2 | −1,48 | [−5,45; +2,66] | 0,472 |
| B3 | −0,78 | [−5,06; +3,69] | 0,722 |
| B4 | −4,74 | [−12,12; +2,33] | 0,192 |
| B5 | −1,34 | [−5,34; +2,82] | 0,516 |
| B6 | −0,61 | [−4,90; +3,89] | 0,779 |
| B7 | −4,79 | [−12,33; +2,44] | 0,196 |
| B8 | −1,47 | [−5,48; +2,71] | 0,480 |
| B9 | −0,57 | [−4,98; +4,03] | 0,800 |

Em todas as linhas: 70 órgãos, 24,71 órgãos efetivos, 152 eventos, 106.051 compras e 1.519.972 itens elegíveis. Os números não arredondados estão em [resultados_variantes.csv](resultados_variantes.csv). Todas as estimativas pontuais mantêm o sinal negativo; a magnitude varia de −0,57 a −5,08 lp. Todos os IC95% incluem zero. A precisão diminui bastante nas referências aritméticas, em especial A2 e B1/B4/B7.

## Tabela 4 — diferenças pareadas em relação a A1

As diferenças de fórmula mais relevantes são A2−A1 = −3,18 lp, IC95% [−8,83; +2,06], p=0,232; A3−A1 = −0,83 [−2,81; +1,18], p=0,400; A4−A1 = −2,38 [−5,65; +0,79], p=0,150; A5−A1 = −0,06 [−0,63; +0,54], p=0,818; B2−A1 = +0,43 [−1,15; +1,95], p=0,598; B5−A1 = +0,57 [−0,97; +2,09], p=0,483. Todos os 13 IC95% pareados incluem zero e todos os valores-p ajustados por Holm são 1,000. Ver [Tabela 4 completa](diferencas_pareadas.csv). A incerteza impede afirmar equivalência: diferenças economicamente importantes como A2 permanecem compatíveis com os dados.

## Tabela 5 — três fontes de sensibilidade

**Fórmula:** na amostra comum, A2 desloca o coeficiente em −3,18 lp, A3 em −0,83, B2 em +0,43 e B5 em +0,57. Estes são os únicos contrastes que isolam a referência. A2 reduz o índice médio do item em 0,413 unidades de log em relação a A1 e produz 88.770 índices que excederiam `|Y|>ln(10)` caso o filtro fosse reaplicado; na comparação principal esses itens são mantidos. A5 é muito próxima de A1 (correlação dos índices 0,991), enquanto A2 tem correlação 0,664. Ver [distribuições](tabelas/distribuicoes_indices.csv).

**Seleção:** ao aplicar a cada fórmula seu próprio filtro de índice extremo, A2 perde 67.849 itens e um evento. Seu coeficiente passa a −0,65 lp na amostra própria; na interseção de 151 eventos e com pesos da análise principal, a mudança atribuível aos itens/compras selecionados é +4,31 lp. A3 perde 4.083 itens e desloca +1,59 lp na comparação de mesmos eventos e pesos; B2 perde 465, com deslocamento pequeno. Ver [cobertura](comparacao_amostras.csv) e [decomposição](tabelas/estimativas_amostras_proprias.csv). A mudança com pesos próprios e a perda de evento alteram o estimando e não são somadas à diferença de fórmula.

**Ponderação:** na mesma amostra, A1 é −1,91 lp com precisão, −3,10 com peso igual por evento e −2,62 com peso proporcional às compras tratadas da janela. A2 é −5,08, −3,71 e −9,52, respectivamente. Ver [todas as ponderações](comparacao_ponderacoes.csv). O último peso é proporcional ao número de compras tratadas do evento; compras sobrepostas entre janelas podem contar em mais de um evento. Essas ponderações mudam o alvo da média e não pertencem à comparação isolada de fórmulas.

## Tabela 6 — dispersão, padronização e granularidade

| Amostra | Eventos / órgãos | A1 | A3 | B2 | B5 |
|---|---:|---:|---:|---:|---:|
| Geral | 152 / 70 | −1,91 | −2,74 | −1,48 | −1,34 |
| Dispersão contemporânea ≤0,80 | 143 / 66 | −3,68 | −3,92 | −3,44 | −3,60 |
| Dispersão histórica pré-evento, regra anterior | 118 / 57 | −2,59 | −3,37 | −1,86 | −1,79 |
| Apresentação padronizada H1 | 130 / 63 | −1,35 | −3,49 | −0,70 | −0,37 |

Coeficientes em lp; [arquivos completos e inferência](tabelas/dispersao.csv) e [dispersão histórica](tabelas/dispersao_historica.csv). O corte contemporâneo ≤0,80 era uma exploração anterior e pode usar informações após a mudança: seus p<0,05 **não são confirmatórios**. A dispersão histórica aplica a regra pré-evento do motor anterior. A padronização H1 é uma regra de categoria independente do resultado de preço. O número de eventos difere entre amostras, logo cada linha tem outra população.

Como sensibilidade temporal separada, A1 mensal usa 800.934 itens, 124 eventos e 58 órgãos, com −4,99 lp; A1 semestral usa 1.941.546 itens, 152 eventos e 70 órgãos, com −2,63 lp. A mudança de granularidade altera simultaneamente cobertura e composição; ver [granularidade_temporal.csv](tabelas/granularidade_temporal.csv). A restrição aos trimestres completos até dezembro de 2025, retirando o trimestre final de 2026 da formação do desfecho, deixa 136 eventos e 67 órgãos; A1 = −1,72 lp. Essa sensibilidade é [documentada para as 14 variantes](tabelas/trimestres_completos.csv). Não se completaram trimestres com observações inexistentes.

## Composição dos índices e influência

A maior diferença de índice A2−A1 ocorre em células com grande dispersão: média −1,291 unidades de log quando `sd_g>0,80`, contra −0,114 nas demais. Também é mais forte em itens de UASGs de alto volume (−0,446 versus −0,373). Medicamentos exibem −0,470 versus −0,383 nos demais itens. Esses valores são **descrições de índices por item**, não coeficientes causais por subgrupo. A diferença B2−A1 é pequena em média, mas chega a −0,228 em células com exatamente três UASGs comparadoras. Ver [diagnosticos_composicao.csv](tabelas/diagnosticos_composicao.csv). A cobertura por produto, trimestre, UASG e modo aparece nesse arquivo e em [distribuicoes_indices.csv](tabelas/distribuicoes_indices.csv).

A exclusão de um CNPJ por vez mantém o coeficiente negativo para A1 (−2,52 a −1,40), A2 (−6,37 a −3,70), A3 (−3,19 a −2,21), B2 (−2,11 a −0,88) e B5 (−1,96 a −0,74). É diagnóstico descritivo de influência, sem reinterpretar os ICs; [dados por órgão](tabelas/influencia_orgaos.csv).

## Tabela 7 — HonestDiD e desfecho secundário

O HonestDiD novo para A1, A2, A3, B2 e B5 **não foi executado**: `HonestDiD` não está instalado no R disponível neste ambiente. A [Tabela 7](tabelas/t7_honestdid.csv) registra o estado, sem inventar intervalos robustos e sem reutilizar a matriz de A1 para outros desfechos. A análise original possui apenas um trimestre pré-tratamento e, portanto, baixa capacidade de detectar violações de tendências paralelas. A ausência dessa extensão impede avaliar se a conclusão específica do HonestDiD depende da referência. O teste principal de sensibilidade, com inferência pareada, está completo.

O desconto `100(1−P/E)` é um desfecho secundário distinto; com as regras originais de orçamento não sigiloso e exclusão de descontos extremos, resultou em +1,47 ponto percentual, 115 eventos e 57 órgãos ([CSV](tabelas/desconto_secundario.csv)). Desconto maior não demonstra preço de mercado menor, pois `E` é a estimativa da Administração e não uma referência externa comparável.

## Figuras e leitura causal

As figuras são [coeficientes](graficos/forest_coeficientes.svg), [diferenças pareadas](graficos/forest_diferencas.svg), [distribuições](graficos/distribuicoes_indices.svg), [diferenças de índices](graficos/diferencas_indices.svg), [referências contra A1](graficos/referencias_vs_A1.svg), [ponderações](graficos/coeficientes_ponderacao.svg) e [cobertura](graficos/cobertura_variantes.svg). Elas exibem itens para descrever distribuição e cobertura, nunca como unidades independentes de inferência.

O sinal negativo é estável nas 14 medidas; a magnitude e a precisão, não. O peso igual entre UASGs em B5 é uma escolha defensável se cada UASG comparadora deve contribuir igualmente para um preço típico de mercado; A1 preserva o estimando e a reprodutibilidade originais, mas dá mais influência às UASGs com muitos itens. A mediana estima o preço típico robusto a caudas; a média aritmética representa o preço esperado de uma compra aleatória por item e é muito sensível à cauda alta. Nenhuma delas se torna preferível por p menor. Concordância de sinais não valida tendências paralelas, ausência de choques simultâneos ou demais hipóteses causais. A conclusão substantiva permanece: há estimativas pontuais negativas, mas os dados não permitem afirmar efeito causal de AF sobre o preço relativo com precisão adequada.
