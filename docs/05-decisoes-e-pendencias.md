# 5. Decisões e pendências

Atualize este arquivo ao tomar uma decisão ou concluir um passo (com data).

## Última tarefa — 16/12/2026

Estudo de efeitos isolados de SRP, sigilo e licitantes sobre `pncp_v3.db`: execução concluída às 13h01,
com ressalvas metodológicas. [Relatório](../analises/isolados_v3_20261214/relatorio.md),
[conclusão](../analises/isolados_v3_20261214/conclusao.md) e
[ampliação de fracasso](../analises/isolados_v3_20261214/fracasso.md).
Mais licitantes se associam a preços relativos menores; SRP e sigilo não apresentam diferença significativa
no preço relativo nos modelos principais. Resultados associativos, sem identificação causal.
A ampliação de fracasso usa Holm sobre quatro testes CR1; bootstrap específico não calculado.
Limitações da implementação e do registro reconstruído estão documentadas no relatório e em `desvios.md`.

## Decisões tomadas

| Data | Decisão | Motivo |
|---|---|---|
| 2026-11-02 | **Não contornar o hCaptcha** do Compras.gov.br (sem solvers, sem tokens, sem endpoints internos) | Controle de acesso deliberado de sistema público |
| 2026-11-02 | Download em duas camadas: PNCP automático (`pncp_arquivos.py`) e depois o navegador com clique manual | O PNCP é público e cobre alguns órgãos; o resto exige o zip |
| 2026-11-02 | Validar os PDFs do PNCP pelo **conteúdo** (tipo + UASG + número), não pelo título | Cada órgão nomeia de um jeito |
| 2026-11-02 | Procurar contratações "irmãs" no PNCP (mesmo CNPJ, número e abertura) | Órgãos como Fortaleza publicam o mesmo pregão duas vezes; os termos ficam na do órgão |
| 2026-11-02 | `pendentes.csv` por pasta, refeito a cada rodada | Saber o que falta baixar à mão |
| 2026-11-03 | Banco SQLite unificado (ainda não criado): carregar **todos os modos de disputa** e filtrar na view; guardar o fornecedor vencedor do item | Evita recarregar a base; a análise escolhe os modos depois |
| 2026-11-03 | `melhor_lance_modo_fechado` em grupo = **só lances enviados na janela** da etapa fechada, igual ao item avulso. Na view do banco, `melhor_lance_apos_fechada` = melhor valor entre etapa aberta e fechada, e `ganho_fechada` parte dele (item AF sem melhora entra com ganho zero) | A coluna guarda o que aconteceu; calcular o ganho só com ela excluiria os itens sem lance fechado e superestimaria a média |
| 2026-11-03 | `dados/pncp.db` criado por `banco_unificado.py`: `id` próprio e `registro_principal` (uma linha por item), `homologado` = situação do item "Homologado", valores em `REAL`, descontos por etapa só em Menor preço | Um item pode ter mais de um registro na API; `NUMERIC` causava divisão inteira; em Maior desconto o lance do PDF pode ser percentual |
| 2026-11-03 | OCR pelo PyMuPDF com `por.traineddata`, no lugar de OCRmyPDF + Tesseract + Ghostscript | Não exige instalar nada no sistema |
| 2026-11-03 | Baixar relatórios **só de pregões Aberto-Fechado com item homologado** (98.461 pregões e 1.779.542 itens na base de 2026-11-03) | No Aberto-Fechado o melhor lance de cada etapa só existe no PDF. No Aberto, usa-se o resultado da API, que é o valor homologado e pode diferir do melhor lance (negociação ou desclassificação) |
| 2026-11-03 | Guardar candidatos que o extrator não lê em `outros_formatos/`, com manifesto; registrar o motivo por compra em `motivos.csv` | O objetivo é ter todo formato com lances e adaptar o leitor depois; "sem termos" misturava ausência real com falha |
| 2026-11-06 | Trazer do PNCP os pregões fora da API Dados Abertos (`coleta_pncp.py`), de 2022-11 a 2026-10, Eletrônico e Presencial, todos os modos, com `compras.fonte = 'pncp'` | Pedido do usuário: a base tinha 29,8% dos Pregões Eletrônicos do PNCP (43,8% no Aberto-Fechado) |
| 2026-11-06 | Duplicado é o mesmo `numeroControlePNCP` ou a irmã com mesmo CNPJ, ano, número e abertura. A irmã não entra em `compras` e fica em `compras_duplicadas` | O mesmo pregão publicado por dois sistemas contaria duas vezes |
| 2026-11-06 | Brutos do PNCP em `dados/brutos_pncp/` (JSON com gzip, sem CSV), recarregados por `--recriar` | A coleta leva dias; sem os brutos, recriar o banco a perderia |
| 2026-11-16 | Varrer o PNCP de 2026-03 a 2026-10 (`baixar_api.py`) e, em paralelo, baixar os zips à mão de 2026-10 para trás (`baixar_manual.py`), com o que já foi feito anotado em disco e em `manual.csv` | Pedido do usuário: as duas frentes andam juntas sem repetir compra |
| 2026-11-16 | Registro do que foi buscado/baixado versionado em `registro/`, um CSV por usuário, mês e origem (`api`/`manual`), só com acréscimo de linhas; divisão entre usuários por `--parte k/n`; inclui as buscas do PNCP sem resultado | Download colaborativo com mais de um usuário sem conflito de merge e sem repetir busca; os PDFs ficam fora do git |
| 2026-11-16 | Lista das compras a baixar versionada em `registro/compras/<mês>.csv`, usada quando não há `pncp.db` | Quem só baixa não precisa copiar os 16 GB do banco |
| 2026-11-17 | Automatizar o clique do download do zip com userscript no navegador real (`baixar_manual.py --auto`, `navegador/compras_auto.user.js`) em vez de Playwright; chamar a URL do zip direto foi descartado | A URL exige um token novo do hCaptcha a cada requisição; o userscript usa o token gerado pelo próprio site, sem marcas de automação, e o usuário resolve os desafios |
| 2026-11-18 | Itens REVISAR da extração: **ficam fora da análise** (filtrar `status_extracao = 'OK'`) os de etapa fechada com lances na tabela mas sem lances na mensagem de encerramento, os sem proposta identificada e os de etapa/desempate sem registro de encerramento. Fornecedor estrangeiro (`Identificador ESTRANG…`) passa a ser lido (parser 1.7.2); participante com lance sem proposta listada vira aviso e o item fica OK, sem conferência manual | Decisão do usuário: na dúvida sobre a etapa, excluir; os valores do participante sem proposta são confiáveis. Na base de 2026-02/03/04/08, 110 itens de 180.909 ficam de fora |
| 2026-11-20 | **Bases separadas por versão do parser.** A base nova `dados/extracao/aberto-fechado_parser-1.9.1.db` reúne todos os meses extraídos na 1.9.1 (desde 22/11/2026, os 43 meses AF: 2023-04 a 2026-10). A base antiga `aberto-fechado_2025-03_a_2026-10.db` mantém os meses em 1.8.0 e 1.9.0, sem itens 1.9.1. **Exceção (20/11/2026 22:00, decisão do usuário):** o Fechado-Aberto inteiro (1.10.0, 22.218 itens) também está na base nova. Modo e versão ficam separados pela pasta em `arquivo_origem` (`fechado-aberto_<mês>`) e por `modo_disputa`/`versao_parser`, e o `analise_etapas.py` usa só os itens do `--modo` pedido | Decisão do usuário: não misturar versões do parser na mesma base (com a exceção do Fechado-Aberto) |
| 2026-11-22 | **Mês de cada item na análise por etapa = primeiro mês do resultado da compra** (primeira lista `registro/compras*/<mês>.csv` em que ela aparece), e não a pasta do PDF. `analise_etapas.py` aplica a regra por padrão; `--mes-da-pasta` reproduz as rodadas antigas | Decisão do usuário. 5.426 compras AF aparecem em mais de um mês; o download pulava a compra já completa em outro mês, então a pasta podia ser um mês posterior (189.573 itens AF e 2.752 FA na base 1.9.1). As 505 compras baixadas em duas pastas têm PDFs idênticos |
| — | Melhor lance da etapa conta mesmo se o fornecedor for desclassificado depois; propostas iniciais entram na etapa aberta | Medir a dinâmica da disputa, não só o resultado |
| 2026-11-18 | **Duas medidas principais** do desconto por etapa nos PDFs, sempre reportadas juntas: **todos os fornecedores** (melhor lance de cada etapa como na disputa) e **só fornecedores válidos** (sem desclassificados, recusados e inabilitados; colunas `_validos` do parser 1.8.0). Procedimento em `analise_etapas.py` ([07, Análise](07-metodologia-de-extracao.md)) | Decisão do usuário. A primeira descreve a dinâmica da disputa; a segunda, o desconto que o órgão obtém de cada etapa. O desconto final é o mesmo nas duas. Em 2026-02 o ganho da fechada é 14,8 e 13,2 p.p. |
| 2026-11-19 | **Layout antigo dos termos** (PDFs emitidos até fev/2025, ex.: compras de 2023): ler pelo texto refeito na ordem visual da página (parser 1.9.0, [04 §4.1](04-formato-dos-relatorios.md)). Onde o relatório não traz o dado: `valor_estimado_total` = estimado × quantidade e, com "Menor Preço / Maior Desconto" na compra, critério do item pelo formato dos valores (`P% (R$ V)` → Maior Desconto; só R$ → Menor Preço; sem valores → vazio). As duas inferências ficam anotadas em `fontes_extracao` | Pedido do usuário (extrair 2023). Sem o total, os itens saem da regressão do `analise_etapas.py` (filtro `valor_estimado_total > 0`); sem o critério, saem da amostra (só Menor Preço). No layout atual, total = unitário × quantidade, e os dois formatos de valor não se misturam num item |
| 2026-11-20 | **Regressão por etapa = efeito fixo de item, em primeira diferença** (`analise_etapas.py`): `100·[ln(após a fechada) − ln(aberto)]` do mesmo item sobre constante (β) e moderadores centrados (licitantes, valor, mês, sigilo, serviço). Erro-padrão agrupado por UASG, que é o conglomerado e não um efeito fixo. Especificação em [07, Análise](07-metodologia-de-extracao.md) | Pedido do usuário: a comparação entre etapas deve absorver tudo que é específico do item, e efeito fixo de UASG não faz isso. O script já estimava assim; o rótulo "efeitos fixos de UASG" usado ao apresentar os 31 meses estava errado. Conferido: o painel empilhado com efeito fixo de item dá os mesmos coeficientes. Nas entradas de análise abaixo, "Regressão (N UASGs)" é o número de conglomerados |
| 2026-11-18 | Itens com lance fechado acima do aberto: manter `após a fechada = mín(aberto, fechado)` (líder sem lance fechado e etapa reiniciada são o funcionamento normal). Desconto final decomposto em **aberta + ganho da fechada + ajuste pós-disputa** (desclassificação/negociação). Lance aberto absurdo, fechado absurdo e "vencedor caiu" viram marcas com sensibilidade, sem corrigir valores | Decisão do usuário a partir da revisão de PDFs de 2026-02. Ver `analise/etapas_pdf_af_20261118/relatorio.md` (seção "Casos com lance fechado acima do aberto") |

## Pendências e próximos passos (por prioridade)

1. **Fechar o suporte a itens em grupo** (parser 1.6.0 lê os PDFs de grupo; ver [04 §4.2](04-formato-dos-relatorios.md)):
   - `melhor_lance_modo_fechado` em grupo = só lances enviados na janela (decidido em 2026-11-03,
     ver tabela acima);
   - testado só em Fortaleza 90119/2025 (Aberto-Fechado, um grupo). Falta testar em outros órgãos e
     em grupo no modo Aberto;
   - o nome do arquivo de grupo dentro do zip do Compras.gov.br é desconhecido, e `selecao.py` só
     aceita `...-item-N.pdf`;
   - verificar se os "parciais" de Fortaleza (90122, 90124, 90128) também são grupos.
2. **Juntar a base do PDF com a base da API** para o matching por etapa:
   - extração de 2026-08 feita em `dados/extracao/aberto-fechado_2026-08.db` (17/11/2026); falta a carga
     no `pncp.db` e os demais meses;
   - chave `id_compra` (do nome do PDF) + `numero_item`, `registro_principal = 1`: liga 97,3% em 2026-08
     (UASG + número dá menos, por zeros à esquerda); ver [07 §7](07-metodologia-de-extracao.md);
   - 1.397 itens de 2026-08 com a compra no banco, mas sem o item: investigar antes da carga;
   - 97 PDFs de 2026-08 sem bloco de item reconhecido (formato a examinar);
   - criar uma análise (`matching_etapas.py`?) com o desconto da etapa aberta, o desconto da etapa
     fechada e o ganho da fechada, com e sem pareamento UASG × item.
3. **Ampliar a amostra de PDFs**:
   - mapear quais órgãos publicam termos no PNCP: varrer AF/Aberto por mês e contar por CNPJ os
     que têm termo (tipo 16/26 com conteúdo válido);
   - priorizá-los no `get.py --orgaos`.
4. **Parser da "Ata Final" do Portal de Compras Públicas** (ver [04 §4.3](04-formato-dos-relatorios.md)).
   Essas compras já estão na base (`fonte = 'pncp'`, `usuario_nome` = "ECustomize Consultoria em Software S.A"),
   mas o `baixar_api.py` não as seleciona (sem `id_compra`) e `_identificar` só reconhece termos do
   Compras.gov.br. Estudar primeiro o exemplo AF de Vitória 123/2025. O modo vem da API; a etapa de cada
   lance precisa de marcos no chat dessa plataforma.

   **Amostra de 2026-11-16** (3 compras AF com resultado de cada uma das 10 plataformas com mais compras na
   base `fonte = 'pncp'`): no período de nov/2025 a out/2026 são ~32 mil compras AF homologadas fora do
   Compras.gov.br, contra ~36 mil dentro.
   - ECustomize (Portal de Compras Públicas, a maior): as 3 com `Ata_Final_*.zip` e `Ata_Parcial_*.zip`.
     É a fonte mais promissora; medir numa amostra maior quantas trazem os lances por etapa.
   - Licitações-e (BB): "Ata do Processo" em PDF com texto, com proposta e melhor lance por fornecedor,
     sem separar etapa aberta e fechada (o histórico de lances só fica no site). Não serve para a etapa.
   - BLL: termos de adjudicação e homologação, sem lances.
   - IPM, Licitanet, Licitar Digital, Betha, Governançabrasil, Portal MG, Bahia: só o edital.
5. **Atas de registro de preços** (PNCP `/atas`, Dados Abertos `modulo-arp`): o usuário perguntou;
   ainda não implementado nem priorizado.
6. Compra marcada `.pncp_parcial` não é reconsultada no PNCP. Se o órgão publicar depois, só o zip
   resolve. Avaliar uma opção `--reconsultar-pncp`.
7. **`baixar_manual.py --auto`** (userscript, desde 2026-11-17). Primeiro teste em 2026-08, com
   `--intervalo 0`: cerca de 6 s por compra e nenhum desafio do hCaptcha em mais de 800 zips. Falta ver
   se o ritmo se mantém em rodadas longas e com mais de um usuário (`--parte`). O Playwright com perfil
   persistente fica como alternativa se o userscript deixar de bastar (risco: mais desafios do hCaptcha).
   Os zips só com relatórios por grupo (cerca de 12%) dependem da pendência 1.
   - **Feito (19/11/2026):** download de 2023 concluído (2023-04 a 2023-12, sem pendentes; ver histórico em
     [07](07-metodologia-de-extracao.md)). Antes de 2023-04 não há compra
     Aberto-Fechado com item homologado (os itens com resultado estão "Em andamento"); decidir se vale tentar o zip
     dessas cerca de 77 compras por uma lista à parte.
   - **Feito (20/11/2026, segunda máquina):** download de 2025-02 a 2024-10 concluído com os 3 navegadores (uma janela
     por navegador, `--parte k/3`): 2025-02 com 2.119 de 2.675 compras com termos, 2025-01 1.961 de 2.500, 2024-12
     2.989 de 3.900, 2024-11 2.660 de 3.362 e 2024-10 2.948 de 3.633 (detalhe por motivo no histórico de
     [07](07-metodologia-de-extracao.md)). **Falta:** 2024-09 a 2024-06 (pausado a pedido; o segundo usuário sobe a partir
     de 2024-01 e tem 2024-03 parcial, combinar onde se encontram), repetir com `--repetir --motivo` as 19 "zip não
     recebido" e as 18 "sem botão de downloads" desses meses, e extrair os PDFs.
   - **Feito (20/11/2026):** 2023 extraído com o parser 1.9.0, que lê o layout antigo dos termos (99% dos PDFs de 2023;
     [04 §4.1](04-formato-dos-relatorios.md)), num banco próprio, `dados/extracao/aberto-fechado_2023-04_a_2023-12.db`:
     96.758 PDFs, OK 96.559, REVISAR 198, ERRO 1; 96.757 itens. Juntado à base `aberto-fechado_2025-03_a_2026-10.db`
     (nome mantido; backup `.antes-2023.db`): 96.754 itens novos (3 já estavam em 2025-09), 985.435 no total.
8. **Usar a tabela `resultados` na análise** (coleta interrompida em 2026-11-03 a pedido do usuário; retoma com `python coleta_resultados.py`): o valor de `itens` diferiu do resultado ativo em 118 de 11.639 itens (1,0%) em dois dias testados.
   Depois da coleta (`coleta_resultados.py`) e da carga (`banco_unificado.py --resultados`), medir a diferença na base toda e decidir
   se `desconto_final` passa a usar o resultado ativo. Os meses de itens já coletados não foram refeitos com a nova chave.
10. **OCR de PDF escaneado**: o PyMuPDF lê o texto, mas perde a linha do título e muda as quebras de linha
    (130 de 427 linhas idênticas num teste com páginas convertidas em imagem), e o parser depende
    delas. O resultado é `ERRO`, sem dado errado. Falta adaptar o parser, de preferência com um PDF
    escaneado real, e aplicar OCR em `pncp_arquivos._identificar`.

11. **Decidir como as análises tratam `fonte = 'pncp'`.** `analise_itens` agora mistura as duas fontes: filtre `fonte` para repetir os números antigos. Ver os cuidados em [06](06-banco-de-dados.md).
    - **Visto em 21/11/2026:** nas outras plataformas a situação do item quase nunca é atualizada. De 40% a 65% dos
      itens `fonte = 'pncp'` publicados em 2023–2024 seguem "Em andamento" (em 2024: ECustomize 86%, Elotech e
      BR Conectado 89%); no Compras.gov.br, essa parcela só é alta nos meses recentes. Análises de desfecho (homologado, fracassado, deserto) devem usar só
      `fonte = 'dados_abertos'`. O modo de disputa é confiável nas duas fontes.
12. **Atualizar compras recentes do PNCP.** A coleta de 2022-11 a 2026-10 terminou em 2026-11-10: 772.894 compras novas, 25,1 milhões de itens e 12,5 milhões de resultados, com 20 compras sem itens. A base passou a ter 97,7% dos Pregões Eletrônicos do PNCP (ver [03](03-fontes-de-dados-e-apis.md) e [06](06-banco-de-dados.md)). `coleta_pncp.py` não recarrega mês já carregado, e os meses recentes têm poucos resultados: 2026-10 tem 112 mil resultados para 714 mil itens, contra 425 mil para 714 mil em 2026-06. Falta uma opção para refazê-los, por exemplo de 2026-06 a 2026-10, daqui a alguns meses.
13. **Medir falsos positivos das irmãs.** A chave foi conferida em 2 pares de Fortaleza; falta conferir uma amostra de `compras_duplicadas`, por exemplo pelo objeto.
14. **Reprocessar 2026-03, 04 e 08 com o parser 1.8.0 e refazer a análise com os campos novos.** Os campos para os
    casos com lance fechado acima do aberto (decisão de 2026-11-18) estão no parser 1.8.0 ([07 §6](07-metodologia-de-extracao.md)):
    `cnpj_melhor_lance_aberto`, `melhor_lance_modo_aberto_outro_fornecedor`, `lider_aberto_lance_fechado`,
    `reinicios_etapa_fechada`, `fornecedores_desclassificados`, `quantidade_desclassificados`,
    `melhor_lance_modo_aberto_validos` e `melhor_lance_modo_fechado_validos`.
    - **Feito (18/11/2026):** 2026-02 reprocessado em `dados/extracao/aberto-fechado_2026-08.db` (34.933 itens, OK 34.917);
      as colunas anteriores ficaram idênticas às da 1.7.x. O banco hoje mistura 1.8.0 (fevereiro) e 1.7.x (demais meses,
      com as colunas novas vazias): filtre por `versao_parser` ao usar os campos novos.
    - **Análise de fevereiro feita (18/11/2026):** `analises/etapas_pdf_af_20261118/fevereiro_campos_novos.py` e a
      seção "Fevereiro com os campos do parser 1.8.0" do `relatorio.md`. Só com fornecedores válidos, o ganho da fechada
      cai de 14,8 para 13,2 p.p. (β de −24,0 para −20,6 log-pontos), o ajuste pós-disputa vai de −4,1 para +0,8 p.p. e a
      moderação pelo nº de licitantes de −6,4 para −2,5. **Decidido (18/11/2026):** as duas medidas são principais
      (tabela de decisões); procedimento replicável em `analise_etapas.py`.
    - **Feito (18/11/2026):** 2025-11 extraído com o parser 1.8.0 (50.259 itens; OK 50.092 PDFs, REVISAR 265) numa nova
      versão da base, `dados/extracao/aberto-fechado_20261118.db` (base anterior + 2025-11, 231.168 itens). Use essa base
      daqui em diante; `aberto-fechado_2026-08.db` fica como versão anterior.
    - **Feito (18/11/2026):** 2025-10 extraído com o parser 1.8.0 na mesma base (60.464 itens; OK 60.150 PDFs, REVISAR 410);
      a base tem 291.632 itens (2025-10, 2025-11 e 2026-02 em 1.8.0; 2026-03, 04 e 08 em 1.7.x).
    - **Feito (18/11/2026):** nova versão da base, `dados/extracao/aberto-fechado_2025-10_a_2026-08.db` (487.848 itens),
      somando a base de outra máquina (`dados/filtrados/aberto-fechado_2025-12_a_2026-07.db`: 2025-12, 2026-01, 05, 06 e 07
      em 1.8.0). Itens repetidos: 1.8.0 substitui 1.7.x, mantendo o mês local (regra em docs/07, histórico). Use esta base
      daqui em diante. Ainda em 1.7.x: 117.319 itens de 2026-03, 04 e 08 (PDFs ausentes aqui). Juntar as duas bases com
      `--db` repetido não funciona: os 29.255 itens repetidos fazem o `analise_etapas.py` parar.
    - **Feito (18/11/2026):** 2025-09 extraído com o parser 1.8.0 na mesma base (55.841 itens; OK 55.469 PDFs, REVISAR 497).
      A base `aberto-fechado_2025-10_a_2026-08.db` (nome mantido) tem 543.689 itens, de 2025-09 a 2026-08.
      A análise dos 8 meses (abaixo) não inclui 2025-09; a dos 9 meses, sim.
    - **Feito (19/11/2026):** 2025-08 extraído com o parser 1.8.0 na mesma base (50.920 itens; OK 50.466 PDFs, REVISAR 769;
      315 PDFs ignorados sem uasg/compra/item, de 14 compras, ver pendência 15). A base (nome mantido) tem 594.609 itens,
      de 2025-08 a 2026-08; backup `aberto-fechado_2025-10_a_2026-08.antes-2025-08.db`. O download de 2025-08 está
      completo: das 3.372 compras, 2.915 completas (nesta pasta ou na de outro mês), 418 zip sem termos, 31 sem a opção
      no site e 8 sem acesso; nenhuma deixou de ser tentada.
    - **Análise dos 10 meses em 1.8.0 (19/11/2026, com `--pncp-db`):** 2025-08 a 2026-02 e 2026-05 a 07; saída em
      `dados/analise_etapas/2025-08_a_2026-07/`. 412.142 itens (todos) e 365.071 (válidos), 22.759 compras, 1.757 UASGs.
      Aberta 19,1% / 19,1%; após a fechada 34,3% / 32,9%; **ganho da fechada 15,2 p.p. (IC 14,9–15,5) e 13,8 p.p.
      (13,5–14,1)**; ganho relativo 18,5% / 16,5%; final 33,6% / 33,7%; final = melhor lance em 70% / 93%. Decomposição
      (360.269): todos 21,9 + 15,9 − 4,1; válidos 19,2 + 13,8 + 0,7 = 33,7. Regressão (1.755 / 1.752 UASGs): β −24,5 e
      −21,4; licitantes −4,8 e −0,8 (p = 0,010); sigilo +1,9 (p = 0,006) e +1,1 (p = 0,09); serviço −1,2 (n.s.) e −2,8
      (p = 0,022). 2025-08 sozinho: aberta 21,2 / 20,7, ganho 14,7 / 13,4 p.p. (o mês tem a etapa aberta mais forte,
      junto com 2026-05). Ganho por mês (todos) entre 14,5 (2025-12) e 16,2 (2025-09); válidos entre 13,1 e 14,9.
      Marcas: líder da aberta sem lance fechado 30%, líder desclassificado 28%, reiniciada 10%, aberto isolado 5%,
      fechado outlier 1,5%; fechado acima do aberto 8,7%.
    - **Feito (19/11/2026):** 2025-06 e 2025-07 (extraídos em 1.8.0 na segunda máquina, banco `junho2025.db`, copiado para
      `dados/filtrados/junho2025.db` e lido só para leitura) incorporados à base `aberto-fechado_2025-10_a_2026-08.db`
      (nome mantido): 2025-06 com 40.649 itens (OK 40.175, REVISAR 474, 2.589 compras) e 2025-07 com 48.917 (OK 48.383,
      REVISAR 534, 2.880 compras, o mês inteiro). Nenhum item repetido. A base tem 684.175 itens, de 2025-06 a 2026-08,
      12 meses completos em 1.8.0. Backup `aberto-fechado_2025-10_a_2026-08.antes-2025-06-07.db`.
    - **Feito (19/11/2026):** 2025-05 e 2025-04 extraídos com o parser 1.8.0 na mesma base (nome mantido; backup
      `aberto-fechado_2025-10_a_2026-08.antes-2025-05-04.db`). 2025-05: 46.523 PDFs (OK 43.962, REVISAR 2.561), 44.483 itens
      gravados (OK 43.962, REVISAR 521), 2.717 compras. 2025-04: 42.563 PDFs (OK 40.354, REVISAR 2.208, ERRO 1), 40.864 itens
      (OK 40.354, REVISAR 510), 2.449 compras. A base tem 769.522 itens, de 2025-04 a 2026-08; os outros meses não mudaram.
      O ERRO é um PDF vazio (`90001-2025_16038405900012025/...-item-101.pdf`, 0 byte, gravado quando o download foi
      encerrado às 14:26). **Resolvido** na extração de 2025-03: a compra também está na lista de março, foi baixada
      inteira lá (134 PDFs) e os itens passaram a ter `arquivo_origem` em 2025-03 (ver abaixo).
    - **Feito (19/11/2026):** 2025-03 extraído com o parser 1.8.0 na mesma base (backup
      `aberto-fechado_2025-10_a_2026-08.antes-2025-03.db`), em duas rodadas: a segunda, pelo cache, só leu os PDFs das
      repetições baixadas durante a primeira. 39.181 PDFs (OK 35.900, REVISAR 3.281), 36.190 itens gravados (OK 35.900,
      REVISAR 290), 2.071 compras; 2.991 PDFs de 133 compras sem bloco de item (pendência 15). A compra
      `16038405900012025` está nas listas de março e de abril: a cópia de março (134 itens) substituiu, pela chave
      (uasg, modalidade, compra, item), os 117 itens de abril, e 2025-04 passou de 40.864 para 40.747 itens. Nenhum item
      repetido. A base tem 805.595 itens, de 2025-03 a 2026-08.
    - **Análise dos 15 meses em 1.8.0 (19/11/2026, com `--pncp-db`):** 2025-03 a 2026-02 e 2026-05 a 07; saída em
      `dados/analise_etapas/2025-03_a_2026-07/`. 604.924 itens (todos) e 535.367 (válidos), 34.237 compras, 1.934 UASGs.
      Aberta 19,6% / 19,5%; após a fechada 34,7% / 33,2%; **ganho da fechada 15,1 p.p. (IC 14,9–15,3) e 13,7 p.p.
      (13,5–13,9)**; ganho relativo 18,4% / 16,5%; final 34,0% / 34,1%; final = melhor lance em 70% / 93%. Decomposição
      (527.801): todos 22,4 + 15,8 − 4,1; válidos 19,7 + 13,8 + 0,7 = 34,1. Regressão (1.932 / 1.927 UASGs): β −24,4 e
      −21,4; licitantes −4,8 e −0,8 (p = 0,007); sigilo +2,1 (p < 0,001) e +1,5 (p = 0,007); serviço −1,1 (n.s.) e −2,3
      (p = 0,007). 2025-03: aberta 20,3, ganho 14,7 / 13,5. Ganho por mês (todos) entre 14,2 (2025-04) e 16,2 (2025-09);
      válidos entre 12,8 e 14,9. Marcas: líder sem lance fechado 29,9%, líder desclassificado 27,7%, reiniciada 10,0%,
      aberto isolado 5,4%, outlier 1,6%; fechado acima do aberto 8,9%.
    - **Nova versão da base (19/11/2026):** `dados/extracao/aberto-fechado_2025-03_a_2026-10.db` = cópia de
      `aberto-fechado_2025-10_a_2026-08.db` (mantida como estava) + `dados/filtrados/aberto-fechado_2026-09_a_2026-10.db`
      (extraído em 1.8.0 em outra máquina, lido só para leitura, hash conferido antes e depois). 2026-09 com 44.068 itens
      e 2026-10 com 39.018 (todos 1.8.0; 84 REVISAR). 316 itens de 2 compras (`98028605900062025`, 309, e
      `92833305900072025`, 7), que estão nas listas de 2025-04 e de 2026-09, já estavam na base como 2025-04, com os
      mesmos PDFs (hash) e os mesmos valores: ficaram como estavam (`INSERT OR IGNORE`). A base tem 888.681 itens, de
      2025-03 a 2026-10, sem item repetido; `integrity_check` ok.
    - **Análise dos 17 meses em 1.8.0 (19/11/2026, com `--pncp-db`, base `aberto-fechado_2025-03_a_2026-10.db`):**
      2025-03 a 2026-02, 2026-05 a 07 e 2026-09 a 10; saída em `dados/analise_etapas/2025-03_a_2026-10/`. 679.977 itens
      (todos) e 601.186 (válidos), 38.602 compras, 2.099 UASGs. Aberta 19,2% / 19,2%; após a fechada 34,4% / 33,0%;
      **ganho da fechada 15,2 p.p. (IC 15,0–15,4) e 13,8 p.p. (13,6–14,0)**; ganho relativo 18,5% / 16,6%; final 33,8% /
      33,9%; final = melhor lance em 70% / 93%. Decomposição (592.998): todos 22,1 + 15,9 − 4,1; válidos 19,4 + 13,9 + 0,7
      = 33,9. Regressão (2.096 / 2.091 UASGs): β −24,5 e −21,5; licitantes −5,0 e −0,9 (p = 0,001); sigilo +2,0
      (p = 0,001) e +1,3 (p = 0,014); serviço −0,7 (n.s.) e −2,1 (p = 0,009). 2026-09: aberta 16,6, ganho 15,9 / 14,4;
      2026-10: aberta 16,7, ganho 16,2 / 14,8 (a etapa aberta desses dois meses é a mais fraca da série, ~3 p.p. abaixo
      da média). Ganho por mês (todos) entre 14,2 (2025-04) e 16,2 (2025-09 e 2026-10); válidos entre 12,8 e 14,9.
      Marcas: líder sem lance fechado 29,7%, líder desclassificado 27,8%, reiniciada 9,8%, aberto isolado 5,5%, outlier
      1,6%; fechado acima do aberto 8,8%.
    - **Feito (19/11/2026, segunda máquina):** 2026-09 e 2026-10 baixados (3 navegadores) e extraídos com o parser 1.8.0
      num banco próprio, `dados/extracao/aberto-fechado_2026-09_a_2026-10.db`: 2026-09 com 44.384 itens (OK 44.321,
      REVISAR 63, 2.265 compras) e 2026-10 com 39.018 (OK 38.997, REVISAR 21, 2.272 compras); nenhum ERRO.
      **Falta:** juntar à base `aberto-fechado_2025-10_a_2026-08.db` (como foi feito com `junho2025.db`) e refazer a
      análise com os 16 meses em 1.8.0. Continuam em 1.7.1: 2026-03, 04 e 08 (PDFs fora desta máquina).
    - **Feito (19/11/2026, segunda máquina):** 2026-03 e 2026-04 reextraídos com o parser 1.8.0 num banco novo,
      `dados/extracao/aberto-fechado_2026-03_04_08.db`: 2026-03 com 45.602 itens (OK 45.578, REVISAR 24) e 2026-04 com
      47.784 (OK 47.756, REVISAR 28); nenhum ERRO. 2026-08 extraído depois no mesmo banco (PDFs copiados da outra
      máquina): 52.543 itens (OK 52.501, REVISAR 42), o mesmo total da 1.7.1; o banco tem 145.929 itens. **Falta:** trocar
      os três meses 1.7.1 da base consolidada por estes e refazer a análise.
    - **Feito em parte (20/11/2026):** 2026-03 e 2026-04 incorporados à base `aberto-fechado_2025-03_a_2026-10.db` (backup
      `.antes-2026-03_04.db`) a partir de `dados/filtrados/aberto-fechado_2026-03_04_08.antes-2026-08.db`, a cópia da segunda
      máquina feita antes de 2026-08 entrar (só 03 e 04; lida só para leitura, hash conferido). Regra: 1.8.0 substitui 1.7.x
      e o que a base já tem em 1.8.0 fica. 76.655 itens 1.7.x substituídos, sem diferença em nenhuma das 34 colunas antigas
      (a 1.8.0 só preencheu as 8 colunas novas); 16.731 já em 1.8.0, idênticos; nenhum item novo; `arquivo_origem` igual em
      todos. Ficam em 1.7.1 47 itens de 6 compras que a reextração não tem (os PDFs não estavam na outra máquina):
      `90006-2026_98742705900062026` (24), `90522-2026_15815405905222026` (7), `90038-2025_92668105900382025` (5),
      `90227-2026_92500305902272026` (4), `91743-2025_94300105917432025` (4) e `90026-2026_98621905900262026` (3). Enquanto
      estiverem em 1.7.1, o `analise_etapas.py` recusa 2026-03 e 04. **Falta:** 2026-08 (o arquivo trazido não o tem) e
      decidir os 47 itens (reextrair as 6 compras ou tirá-las da base).
    - **Feito (20/11/2026):** 2026-08 em 1.8.0 incorporado a partir do banco completo da segunda máquina,
      `dados/filtrados/aberto-fechado_2026-03_04_08.db` (145.929 itens; só leitura, hash conferido; backup `.antes-2026-08.db`):
      40.617 itens 1.7.x substituídos (colunas antigas iguais, salvo `quantidade_fornecedores` em 1 item), 2026-03 e 04
      iguais aos já incorporados. A pedido do usuário, as 6 compras sem reextração (47 itens 1.7.1) foram tiradas da base
      (ficam nos backups). **Pendência 14 concluída:** a base tem 985.388 itens, todos em 1.8.0 ou 1.9.0.
    - **Feito (20/11/2026):** 2024-01 e 2024-02 (baixados pelo segundo usuário) extraídos com o parser 1.9.0, escolhido pelo
      usuário após teste em amostra (50 compras por mês: 1.8.0 gravou 2 de 1.756 itens, layout antigo; 1.9.0, 1.756), em
      `dados/extracao/aberto-fechado_2024-01_a_2024-02.db`: 2024-01 com 14.076 itens (REVISAR 38) e 2024-02 com 17.142
      (REVISAR 23). Juntados à base (backup `.antes-2024-01_02.db`), sem chave repetida: 1.016.606 itens. Ainda sem
      download: 2024-03 (parcial) a 2024-09 (ver pendência 7).
    - **Feito (20/11/2026):** 2024-12 (download completo, conferido no registro), 2025-01 e 2025-02 extraídos com o parser **1.9.1** (termos de
      transição, [04 §4.1](04-formato-dos-relatorios.md)) em `dados/extracao/aberto-fechado_2024-12_a_2025-02.db`: 53.551,
      38.401 e 40.931 itens; REVISAR 274, 269 e 267 (com a 1.9.0 foram 1.695, 2.583 e 1.409). Juntados à base às 16:50 e **retirados dela às 17:35** por decisão do
      usuário (bases separadas por versão, tabela de decisões): a base antiga voltou ao backup `.antes-2024-12_2025-02.db`
      e a versão com os três meses ficou em `.com-1.9.1_20261120.db`. 2024-01/02 também foram reextraídos em 1.9.1
      (só a compra `98600105008532023` muda: 11 itens com lance aberto diferente). Os cinco meses estão na base nova
      `dados/extracao/aberto-fechado_parser-1.9.1.db` (164.101 itens). 2024-11 (1.9.1, outra máquina; 45.775 itens, REVISAR 273) entrou
      na base nova em 20/11/2026 a partir de `dados/filtrados/aberto-fechado_2024-11_a_2024-12.db` (o 2024-12 desse arquivo é idêntico ao da base):
      agora 209.876 itens, seis meses. **Pendente:** ver se há termos de transição em 2023
      e reextrair na 1.9.1 os demais meses, se o usuário quiser a base nova completa.
    - **Feito (20/11/2026, segunda máquina):** 2024-12 e 2024-11 extraídos com o parser 1.9.1 num banco próprio,
      `dados/extracao/aberto-fechado_2024-11_a_2024-12.db` (99.326 itens; `integrity_check` ok): 2024-12 com 53.551
      (OK 53.277, REVISAR 274; igual à extração da outra máquina) e 2024-11 com 45.775 (OK 45.502, REVISAR 273); nenhum
      ERRO. **Feito (20/11/2026 19:00):** 2024-11 juntado à base `aberto-fechado_parser-1.9.1.db` (2024-12 já estava lá, idêntico).
    - **Feito (20/11/2026 20:35, máquina do primeiro usuário):** 2024-03 a 2024-09 (download manual concluído, Firefox) extraídos
      com o parser 1.9.1 num banco próprio, `dados/extracao/aberto-fechado_2024-03_a_2024-09.db` (257.156 itens, todos 1.9.1;
      `integrity_check` ok). Por mês (itens; REVISAR): 2024-03 19.911 (44), 04 28.379 (68), 05 32.208 (81), 06 37.658 (137),
      07 48.909 (213), 08 47.016 (161), 09 43.075 (159). Seis PDFs em ERRO, fora do banco: 4 vazios (0 bytes) em 2024-08
      (compras `08002405900012024`, `92656005900092024`, `98742505900542024`, `98756505900852024`; baixar de novo) e 2
      escaneados (OCR sem texto útil: `98591505900142024` em 07, `98233305900462024` em 09). **Feito (20/11/2026 20:50):**
      juntado à base `aberto-fechado_parser-1.9.1.db` (backup `.antes-2024-03_09.db`): 254.364 itens novos; 2.792 itens de 70
      compras já estavam na base em 2024-11 a 2025-02 (mesmo hash, colunas idênticas; compras nas listas de dois meses) e
      ficaram no mês da base. Base: 464.240 itens, 13 meses (2024-01 a 09, 2024-11 a 2025-02; falta 2024-10).
      **Pendente:** repetir as "sem botão de downloads" de 2024-03 a 09 (1.070 compras) e os 4 PDFs vazios.
    - **Feito (21–22/11/2026, primeira máquina): base nova completa.** Os 28 meses Aberto-Fechado que faltavam (2023-04 a 12,
      2025-03 a 12, 2026-01 a 09) foram extraídos com o parser 1.9.1 (cópia do código em `ab2347e`), lendo os PDFs de
      `D:\PNCP - BACKUP` (só leitura), um mês por execução, direto na base (backup `.antes-restantes.db`). 944.802 PDFs:
      OK 940.630, REVISAR 4.170, ERRO 2 (`16038405900012025` item 101 em 2025-04, PDF vazio; `94300105008372023` item 3 em
      2023-09, escaneado). Base: **1.401.825 itens**, `integrity_check` ok; Aberto-Fechado 1.379.607 (1.9.1; REVISAR 6.090)
      em **41 meses (2023-04 a 2026-09; faltam 2024-10 e 2026-10**, cujos PDFs estão só na segunda máquina); Fechado-Aberto
      22.218 (1.10.0) inalterado. Nenhuma linha anterior foi perdida (3 mudaram de pasta, colunas iguais). **Compras em
      dois meses:** 505 compras estão nas pastas de dois meses (a lista é por mês do resultado), com PDFs idênticos (amostra
      de 40 compras, 1.687 PDFs, hash igual). Como a gravação é `INSERT OR REPLACE` por item, cada item ficou uma vez só, no
      mês extraído por último (quase sempre o mais antigo do par; 29.379 itens). Os totais do período não mudam; só a
      atribuição ao mês (ex.: 2026-05 tem 33.115 itens na base e 43.341 extraídos). A extração parou 4 vezes por falta de
      memória (8 GB) e terminou com um vigia fora do Claude Code que relança o script. **Feito (22/11/2026 15:25):** 2024-10 e
      2026-10, copiados pelo usuário para o `D:`, também extraídos (ver abaixo). **Decidido (22/11/2026):** na análise, o mês do item é o primeiro mês do
      resultado da compra (tabela de decisões); a base não muda.
    - **Feito (22/11/2026 15:25): 2024-10 e 2026-10** extraídos do mesmo jeito (backup `.antes-2024-10_2026-10.db`):
      2024-10 com 56.932 PDFs (OK 56.747, REVISAR 184, ERRO 1, escaneado: `15813105900222024` item 71) e 56.931 itens;
      2026-10 com 39.020 PDFs (OK 38.997, REVISAR 23) e 39.018 itens. 89.958 itens novos; 5.991 já estavam na base (compras
      baixadas também em outro mês) e só mudaram de pasta, com as demais colunas iguais; nenhuma linha perdida;
      `integrity_check` ok. **Base completa:** 1.491.783 itens; Aberto-Fechado 1.469.565 (1.9.1; REVISAR 6.273) nos **43 meses
      (2023-04 a 2026-10)**; Fechado-Aberto 22.218 (1.10.0) inalterado.
    - **Testes do desenho causal A × AF executados (23/11/2026):** [`analises/testes_desenho_causal_20261123/relatorio.md`](../analises/testes_desenho_causal_20261123/relatorio.md),
      com pré-registro em `protocolo.md` (commit `ff8b2d2`, antes das estimativas). Estudo de eventos na unidade compradora,
      Compras.gov.br, 2022-01 a 2026-03: 152 mudanças de regime (76 A → AF e 76 AF → A, 70 CNPJs, ~25 efetivos), DiD empilhado
      com controles limpos e pesos de precisão. **Efeito do AF no preço: −1,9 lp, IC95 [−5,7; +1,9], p = 0,32.** Os quatro
      testes de falsificação passam (pré-tendência, simetria, índice do estimado e placebo no tempo). Leitura (b) do protocolo:
      sem evidência de efeito; o poder para −4,5% era de 54% (efeito mínimo detectável de 6,25 lp). Alternativas entre 0 e
      −4,5 lp; só a imputação BJS por produto × trimestre rejeita (−3,6 lp, p = 0,04); por mês dá −0,6. Sucesso, deserção,
      prazo, desconto e fornecedor novo: nada significativo depois de Holm. Matching de itens descritivo: −4,5 lp (AIPW e
      entropia), frágil (Γ de Rosenbaum 1,25; valor de robustez de 3,2%). **Decisão:** a associação de ≈ −4,5% entre unidades
      não se confirma dentro da unidade com a precisão disponível. **Pendências:** (1) a API deixou de trazer o CATMAT a partir
      de 2026-04 (6 mil de 167 mil itens em 2026-05); uma nova coleta ampliaria as janelas; (2) PDFs do Aberto das unidades que
      mudaram de modo, lista em `lista_aberto/` (3.466 compras de prioridade 1), mais `--modo aberto` e parser do Aberto, para o
      desenho intraleilão; (3) heterogeneidade por competição esperada (−5,0 lp com competição baixa, +0,4 com alta; não
      significativa) fica como hipótese para um próximo pré-registro. **Desconto** (exame exploratório, relatório §11): efeito
      do AF de +1,40 p.p., IC95 [+0,02; +2,66], p = 0,048. Não resiste a Holm (0,24) nem à aleatorização (0,09–0,21). Com
      pesos iguais dá +0,3 p.p. Decomposição numa amostra comum (112 eventos; identidade exata): log(R/P) +2,0 lp =
      estimado contra o mercado +2,4 − preço −0,3 + mix −0,7. Nenhum componente é significativo. O desconto sobe porque o
      estimado sobe, não porque o preço cai. **Referências e dispersão** (exploratório, relatório §12):
      - com todas as células, a referência não muda nada: média de itens, média geométrica dos preços médios por UASG
        (peso igual por unidade externa, ≥ 3 itens de ≥ 3 UASGs) ou mediana entre UASGs dão −1,4 a −1,9 lp, sem
        significância;
      - sem o quarto de células mais disperso (dp do log entre as outras UASGs > 0,80), o efeito vai a −3,7/−3,8 lp, com
        p de 0,007 a 0,03, e fica em −3,5 a −4,5 lp nos cortes p50 e p25;
      - continuam 106 a 150 eventos e 49 a 68 órgãos (18 a 23 efetivos); pré-tendência e simetria passam;
      - as células excluídas são quase só ruído (IC de ±10 lp);
      - com pesos iguais o efeito é mais fraco (−2,3 a −3,7);
      - como o corte foi escolhido depois de ver os resultados, falta pré-registrar a definição e confirmar em dados novos.
    - **Replicação adaptada de Athey, Levin e Seira (2011), Fase 1 (24/11/2026, exploratória):** [`analises/replicacao_athey_levin_seira_20261124/relatorio.md`](../analises/replicacao_athey_levin_seira_20261124/relatorio.md).
      - **Escore e suporte:** com o histórico da UASG, a AUC é 0,98, e só 15 mil de 92 mil compras ficam em [0,075; 0,925].
      - **AF × Aberto (lp):**
        - por item: −4 a −6, com IC sem zero, inclusive com efeito fixo de UASG;
        - por compra: OLS com controles, interações e matching ficam entre 0 e −2,5, sem significância.
      - **Seleção:** nas compras com 100% dos itens homologados, a associação some.
      - **Painel:** a especificação de 16/11 nesta amostra dá −6,2 lp.

      **Decisão:** tudo é descritivo, sem interpretação causal. O estudo de eventos (−1,91) segue como referência.
      **Pendência:** a fase estrutural (Fase 2) não foi iniciada.
    - **Sensibilidade HonestDiD do estudo de eventos (24/11/2026, exploratório):** [`analises/honestdid_sensibilidade_20261124/relatorio.md`](../analises/honestdid_sensibilidade_20261124/relatorio.md).
      - **Execução:** pacote oficial `HonestDiD` 0.2.8, em R 4.6.2, com a matriz de covariância conjunta agrupada por órgão.
      - **Perfil:** −2 = +0,5; 0 = −3,1; +1 = −3,1 lp. Há **um único pré-período**, com EP de 3,6 lp. O pré-teste só detecta,
        com 80% de poder, tendências de ~10 lp por trimestre.
      - **Conjuntos robustos:** **nenhum exclui zero**, em nenhuma restrição ou especificação, então não há ponto de
        quebra. Com M̄ = 1, (a) [−12,4; 7,1] e (b) [−14,3; 9,5]. Com Δ^SD, M = 0–3, (a) de [−14,2; 9,0] a [−15,5; 10,3].
      - **Estimando:** o perfil dinâmico não é o do M0. Nos mesmos eventos, −3,2 contra −1,3 lp.

      **Decisão:** a análise não traz evidência adicional a favor do AF, só amplia a incerteza. **Pendência:** mais
      pré-períodos com precisão (painel mais longo ou mais eventos) antes de qualquer teste confirmatório.
    - **Composição dos produtos e efeito do AF no preço (23/11/2026, exploratório):** [`analises/composicao_precos_medicamentos_20261123/relatorio.md`](../analises/composicao_precos_medicamentos_20261123/relatorio.md).
      - **O efeito está nos demais materiais,** não nos medicamentos (classe 6505): −2,3 lp em A (p = 0,26) e −4,1 lp em G
        (p = 0,015), contra +0,4 e −1,3 lp nos medicamentos, com IC de ±11 lp em 41–42 eventos e ~7 órgãos efetivos.
      - **A interação AF × medicamentos não é identificável:** 8,5–9 órgãos efetivos e efeito mínimo detectável de 16–22 lp.
      - **Composição fixa:** os produtos continuados cobrem só 10–15% dos itens. O índice dá −8,5 lp em A (p = 0,05) e −3,7
        em G (p = 0,24); as diferenças contra o índice original não são significativas.
      - **Decomposição em G** (identidade exata): −5,3 lp = −3,7 de preço de comparáveis − 0,8 de recomposição − 0,7 de
        entrada e saída.

      **Decisão:** não há evidência de que a composição explique a diferença de preço, mas o teste de composição fixa tem
      pouco poder. **Pendência:** janelas mais longas para aumentar os produtos continuados, com protocolo novo.
    - **Investigação complementar (23/11/2026, exploratória):** [`analises/investigacao_bjs_dispersao_composicao_20261123/relatorio.md`](../analises/investigacao_bjs_dispersao_composicao_20261123/relatorio.md).
      - **BJS × estudo de eventos com os mesmos itens, eventos, controles e janela:** a troca de estimador muda −1,8 lp em A
        (p = 0,56) e +0,1 lp em G (p = 0,94). A diferença anterior não é efeito do estimador. O BJS do evento só imputa
        cerca de 30% dos itens pós-troca, e com pesos iguais o resultado G some (−0,96 / −0,04 lp).
      - **Filtros de dispersão na amostra comum** (eventos, controles e pesos fixos): contemporâneo −3,99 lp, histórico −1,58
        lp, diferença −2,46 (p = 0,13). A falta de histórico (25% dos pares item–evento) não muda com a troca de modo; é
        explicada pela raridade do produto.
      - **Composição:** na troca, a parcela de medicamentos cai na adoção do AF (−4,3 p.p.) e sobe no abandono (+2,2), no
        trimestre da troca e sem pré-tendência (com sinal −3,2 p.p., p = 0,004, Holm 0,06). Repetição de produtos e
        estimado mudam de forma assimétrica e fraca; elegibilidade ao filtro, quantidade e nº de itens não mudam.

      **Pendência:** estimar o efeito no preço em separado para medicamentos e para os demais itens (novo protocolo).
    - **Robustez do corte de dispersão (23/11/2026, exploratório):** [`analises/robustez_dispersao_20261123/relatorio.md`](../analises/robustez_dispersao_20261123/relatorio.md),
      15 testes com protocolo prévio e comando único (`executar_todos.py`). O motor novo reproduz M0 (−1,91 lp) e M1 (−3,76 lp).
      - **O corte contemporâneo desloca a estimativa, mas a diferença não é significativa:** −2,7 lp nos 144 eventos comuns
        (p = 0,14) e −2,4/−2,5 lp com controles, janelas e pesos idênticos (p ≈ 0,2).
      - **O −3,76 não é robusto.** Com dispersão medida antes da janela, dá −1,40 lp (p = 0,50); com ponderação contínua,
        −0,57; com produtos de apresentação padronizada (sem preço), −1,97.
      - **Sem heterogeneidade formal:** diferença baixa − alta de −3,4 lp, p = 0,44.
      - **Inferência e influência não mudam as conclusões:** os sete métodos concordam, e nenhum órgão domina (22 a 25
        efetivos).
      - **A composição muda na troca:** −3,2 p.p. de medicamentos (Holm 0,09), menos produtos repetidos e estimado +3 lp
        (p = 0,06).
      - **O BJS dá estimativas mais negativas** que o empilhado em todas as amostras (−3,6 a −5,3 lp), com menos itens
        imputáveis.
      - **Validação futura:** especificação candidata única (G, dispersão pré-tratamento ≤ 0,80). Os eventos futuros já
        detectados (≈ 27 utilizáveis) dão efeito mínimo detectável de 13 lp.

      **Decisão:** não tratar o −3,76 como resultado. O efeito segue compatível com 0 a −5%. **Pendências:** investigar a
      diferença empilhado × BJS nos mesmos itens; reduzir o ruído com os PDFs do Aberto antes de qualquer teste
      confirmatório.
    - **Parecer sobre o desenho causal A × AF (23/11/2026):** [`analises/parecer_desenho_causal_20261123/parecer.md`](../analises/parecer_desenho_causal_20261123/parecer.md).
      Revisa todos os estudos e acrescenta diagnósticos só de leitura (nenhum efeito novo estimado). O modo é política da
      unidade, adotada em regimes; o matching por CNPJ compara UASGs diferentes (≥ 86% do suporte), com falha de balanço no
      estimado (+14%) e ~4 órgãos efetivos. Na mesma UASG, só 0,24% dos itens AF têm par A a até 90 dias. A etapa aberta do
      AF fica 12% acima do preço final do Aberto: o ganho da fechada (15 p.p.) não é o efeito do modo. **Recomendação:**
      estudo de eventos na unidade compradora (164 A → AF e 108 AF → A no Compras.gov.br; efeito mínimo detectável de 6–8%
      com ±6 meses), pré-registrado; complemento intraleilão com os PDFs do Aberto (proposta inicial → preço final; entrada
      como desfecho). Licitantes como desfecho ou canal, não como controle. **Pendências:** pré-registro; base unidade × mês;
      lacuna de CATMAT nos itens de 2026 (29%); lista do Aberto das unidades que mudaram de modo; `--modo aberto` e parser do
      Aberto com propostas iniciais, marca, ME/EPP e lances com horário.
    - **Licitantes como controle do matching A × AF: lista do Aberto a baixar (23/11/2026).** O número de licitantes só está
      nos PDFs, e os do modo Aberto não foram baixados. [`analises/aberto_licitantes_matching_20261123/`](../analises/aberto_licitantes_matching_20261123/README.md)
      refaz quem entra nos matchings (mensal de 13/11 e anual com sigilo de 17/11) e lista as compras Aberto, por prioridade:
      1 = mensal, 45 compras; 2 = anual principal, +2.702; 3 = anual simples, +3.112 (5.859 no total, 87 órgãos, 2023-04 a
      2026-10), em `compras_aberto.csv` e `compras_por_mes/<AAAA-MM>.csv`. Lado AF já na base: 92% dos itens do anual,
      mas só 9% do mensal (compras grandes "sem a opção no site" ou com zip parcial). **Em aberto:** `baixar_manual.py`/`registro.py`
      só aceitam `aberto-fechado` e `fechado-aberto` (falta `--modo aberto`); conferir se o parser lê o relatório do Aberto;
      licitantes é posterior à escolha do modo (o protocolo de 17/11 não o controla de propósito), então entra como
      sensibilidade. Achado: no `resultados.json` de 17/11, `principal_condicoes_ano_logp` guarda a subamostra com estimado
      válido (a 2ª chamada com o mesmo nome sobrescreve a da amostra toda); para sigilo = 0 coincidem, para sigilo = 1 não
      (5.697 contra 6.038 estratos).
    - **Todas as análises refeitas na base completa (22/11/2026):** relatório em
      [`analises/etapas_completo_20261122/relatorio.md`](../analises/etapas_completo_20261122/relatorio.md); dados em
      `dados/analise_etapas/completo_20261122/`. O `analise_etapas.py` (AF e FA) reproduz exatamente as rodadas de referência.
      Os estudos de 18/11 (4 meses de 2026) foram estendidos à base inteira e aos dois modos por `complementares.py` e `economia.py`:
      - **Regressão:** 13 sensibilidades. O efeito médio vai de −16 a −32 log-pontos. Licitantes é o moderador robusto,
        com ganho em "U" invertido: 2 p.p. com 1 licitante, 18–19 com 3–10, 12 com mais de 10.
      - **Sigilo no AF:** reduz a chance de a fechada melhorar o preço (−6,5 p.p., robusto). Na magnitude, +3,0 log-pontos
        na principal, mas some dentro da UASG (S7) e se inverte com peso por compra (S6) e na agregada (S12); não é robusto.
      - **Testes por grupo:** o ganho em p.p. não difere entre material e serviço nem entre orçamento aberto e sigiloso
        (Holm p ≥ 0,12).
      - **Economia potencial da fechada:** R$ 28,4 bi com todos os fornecedores, R$ 23,6 bi só com os válidos; 79% está
        em 1% dos itens.
      - **FA × AF:** nas 168 UASGs que usam os dois modos, o desconto final do FA é 4,8 p.p. menor (IC 2,8–6,9), com o mesmo
        número de licitantes; a diferença está na 2ª etapa. É associação.
    - **Análise dos 43 meses (22/11/2026, base completa, regra do primeiro mês, com `--pncp-db`): resultado de referência.**
      Saída em `dados/analise_etapas/2023-04_a_2026-10_parser-1.9.1/`. 1.337.832 itens (todos) e 1.196.727 (válidos), 73.464
      compras, 2.501 UASGs; 196.872 itens mudam de mês pela regra. Aberta 19,4% / 19,4%; após a fechada 34,7% / 33,4%;
      **ganho da fechada 15,4 p.p. (IC 15,2–15,5) e 14,1 p.p. (13,9–14,2)**; ganho relativo 18,7% / 16,9%; final 34,3% /
      34,4%; final = melhor lance em 72% / 92%; a fechada melhora 91% / 92% dos itens. Decomposição (1.179.225): todos
      22,1 + 16,0 − 3,7; válidos 19,5 + 14,1 + 0,8 = 34,4. Regressão (2.501 / 2.495 UASGs): β −24,8 e −22,0; licitantes −5,1
      e −1,4 (p < 0,001); sigilo +3,1 e +2,2 (p < 0,001); serviço −0,4 (n.s.) e −1,6 (p = 0,047). Marcas: líder sem lance
      fechado 29,2%, líder desclassificado 25,8%, reiniciada 9,0%, aberto isolado 5,2%, outlier 1,5%; fechado acima do
      aberto 8,5%. Meses novos: 2024-10 com 51.783 itens, 2.784 compras, aberta 19,7, ganho 15,5 / 14,3; 2026-10 com 35.074
      itens, 2.188 compras, aberta 16,7, ganho 16,2 / 14,8. Os números praticamente repetem os dos 41 meses.
    - **Análise dos 41 meses (22/11/2026, base nova só 1.9.1, com `--pncp-db`):** 2023-04 a 2026-09 sem 2024-10. Saída em
      `dados/analise_etapas/2023-04_a_2026-09_parser-1.9.1/`, já com a regra do primeiro mês do resultado. A primeira rodada,
      pelo mês da pasta, está em `..._mes-da-pasta/`. Médias, decomposição, marcas e coeficiente principal são idênticos nas duas;
      com a regra, aparece um 2024-10 parcial (6.652 itens de 127 compras baixadas em outras pastas), e as interações quase
      não mudam (todos: licitantes −4,99, sigilo +3,08, serviço −0,69 n.s.; válidos: −1,34, +2,24, −1,82 com p = 0,028).
      Os números abaixo valem para as duas. 1.256.422 itens (todos) e 1.123.630 (válidos), 68.604
      compras, 2.431 UASGs. Aberta 19,4% / 19,4%; após a fechada 34,8% / 33,4%; **ganho da fechada 15,4 p.p. (IC 15,2–15,5)
      e 14,1 p.p. (13,9–14,2)**; ganho relativo 18,7% / 16,9%; final 34,3% / 34,4%; final = melhor lance em 72% / 92%; a
      fechada melhora 91% / 92% dos itens. Decomposição (1.106.809): todos 22,1 + 16,0 − 3,7; válidos 19,6 + 14,1 + 0,8 = 34,4.
      Regressão (2.431 / 2.425 UASGs): β −24,8 e −21,9; licitantes −5,0 e −1,3 (p < 0,001); sigilo +3,1 e +2,2 (p < 0,001);
      serviço −0,7 (n.s.) e −1,8 (p = 0,028). Marcas: líder sem lance fechado 29,3%, líder desclassificado 25,9%, reiniciada
      9,1%, aberto isolado 5,1%, outlier 1,5%; fechado acima do aberto 8,5%. Os números são praticamente os dos 34 meses
      (base mista), agora com uma versão só do parser e 2024-03 a 09 e 2024-11 incluídos. Por mês, o ganho da fechada fica
      entre 14,3 e 18,1 p.p. (todos) desde 2023-06; a aberta sobe de ~13–17% em 2023 para ~17,5–22,5% a partir de 2024-04.
    - **Análise dos 34 meses (20/11/2026, com `--pncp-db`; feita sobre a base mista, hoje `.com-1.9.1_20261120.db`):** 2023-04 a 2024-02, 2024-12 a 2026-10, todos; saída em
      `dados/analise_etapas/2023-04_a_2026-10_34meses/`. 1.048.923 itens (todos) e 931.983 (válidos), 57.676 compras,
      2.357 UASGs. Aberta 19,0% / 18,9%; após a fechada 34,4% / 32,9%; **ganho da fechada 15,4 p.p. (IC 15,2–15,6) e
      14,1 p.p. (13,9–14,2)**; ganho relativo 18,6% / 16,8%; final 33,8% / 33,9%; final = melhor lance em 71% / 92%.
      Decomposição (918.581): todos 21,7 + 16,1 − 3,9; válidos 19,0 + 14,1 + 0,8 = 33,9. Regressão (efeito fixo de item
      em primeira diferença; 2.356 / 2.349 UASGs como conglomerados): β −24,8 e −21,8; licitantes −5,2 e −1,3
      (p < 0,001); sigilo +2,4 (p < 0,001) e +1,7 (p = 0,001); serviço 0,0 (n.s.) e −1,4 (p = 0,079, deixou de ser
      significativo a 5%). Meses novos: 2024-12 aberta 17,9, ganho 15,1 / 14,1; 2025-01 aberta 17,5, ganho 15,0 / 13,9;
      2025-02 aberta 18,1, ganho 15,5 / 14,6. Marcas: líder sem lance fechado 29,5%, líder desclassificado 26,9%,
      reiniciada 9,4%, aberto isolado 5,4%, outlier 1,5%; fechado acima do aberto 8,6%.
    - **Análise dos 31 meses (20/11/2026, com `--pncp-db`):** 2023-04 a 2024-02 e 2025-03 a 2026-10, todos; saída em
      `dados/analise_etapas/2023-04_a_2026-10_31meses/`. 928.319 itens (todos) e 826.076 (válidos), 51.093 compras, 2.291
      UASGs. Aberta 19,1% / 19,0%; após a fechada 34,5% / 33,0%; **ganho da fechada 15,4 p.p. (IC 15,3–15,6) e 14,0 p.p.
      (13,9–14,2)**; ganho relativo 18,7% / 16,8%; final 33,9% / 34,0%; final = melhor lance em 71% / 93%. Decomposição
      (814.145): todos 21,8 + 16,1 − 4,0; válidos 19,1 + 14,1 + 0,8 = 34,0. Regressão (2.290 / 2.284 UASGs): β −24,9 e
      −21,8; licitantes −5,2 e −1,3 (p < 0,001); sigilo +2,4 (p < 0,001) e +1,7 (p = 0,001); serviço −0,3 (n.s.) e −1,6
      (p = 0,041). Meses novos: 2024-01 aberta 16,0, ganho 17,5 / 16,0 (12.000 itens, 603 compras); 2024-02 aberta 18,1,
      ganho 16,0 / 15,0. Marcas: líder sem lance fechado 29,4%, líder desclassificado 26,9%, reiniciada 9,4%, aberto
      isolado 5,4%, outlier 1,5%; fechado acima do aberto 8,5%.
    - **Análise dos 29 meses (20/11/2026, com `--pncp-db`):** 2023-04 a 2023-12 e 2025-03 a 2026-10, todos; saída em
      `dados/analise_etapas/2023-04_a_2026-10_29meses/`. 901.622 itens (todos) e 801.986 (válidos), 49.808 compras, 2.272
      UASGs. Aberta 19,2% / 19,0%; após a fechada 34,6% / 33,0%; **ganho da fechada 15,4 p.p. (IC 15,2–15,6) e 14,0 p.p.
      (13,8–14,2)**; ganho relativo 18,7% / 16,7%; final 33,9% / 33,9%; final = melhor lance em 71% / 93%. Decomposição
      (790.759): todos 21,9 + 16,1 − 4,0; válidos 19,1 + 14,0 + 0,8 = 33,9. Regressão (2.271 / 2.266 UASGs): β −24,8 e
      −21,8; licitantes −5,2 e −1,3 (p < 0,001); sigilo +2,4 (p < 0,001) e +1,7 (p = 0,001); serviço −0,4 (n.s.) e −1,7
      (p = 0,030). Meses novos: 2026-03 aberta 22,2, ganho 16,0 / 14,3; 2026-04 aberta 21,4, ganho 15,5 / 13,5; 2026-08
      aberta 18,1, ganho 15,3 / 14,0. Marcas: líder sem lance fechado 29,5%, líder desclassificado 27,0%, reiniciada 9,5%,
      aberto isolado 5,5%, outlier 1,5%; fechado acima do aberto 8,6%.
    - **Análise dos 26 meses (20/11/2026, com `--pncp-db`, base com 2023):** 2023-04 a 2023-12 (parser 1.9.0) e os 17 meses
      da análise anterior (2026-03, 04 e 08 de fora, ainda em 1.7.x quando rodou); saída em
      `dados/analise_etapas/2023-04_a_2026-10/`. 767.295 itens (todos) e 683.038 (válidos), 43.460 compras, 2.201 UASGs.
      Aberta 18,9% / 18,8%; após a fechada 34,3% / 32,9%; **ganho da fechada 15,4 p.p. (IC 15,2–15,6) e 14,0 p.p.
      (13,8–14,2)**; ganho relativo 18,6% / 16,7%; final 33,7% / 33,8%; final = melhor lance em 71% / 92%. Decomposição
      (673.763): todos 21,6 + 16,1 − 3,9; válidos 19,0 + 14,0 + 0,8 = 33,8. Regressão (2.199 / 2.195 UASGs): β −24,6 e
      −21,7; licitantes −5,2 e −1,4 (p < 0,001); sigilo +2,3 (p < 0,001) e +1,7 (p = 0,001); serviço −0,4 (n.s.) e −1,6
      (p = 0,045). Marcas: líder sem lance fechado 29,4%, líder desclassificado 26,7%, reiniciada 9,4%, aberto isolado 5,4%,
      outlier 1,5%; fechado acima do aberto 8,5%.
    - **Análise só de 2023 (20/11/2026, com `--pncp-db`):** saída em `dados/analise_etapas/2023-04_a_2023-12/`. 87.318 itens
      (todos) e 81.852 (válidos), 4.858 compras, 673 UASGs. Aberta 16,6% / 16,1%, a mais fraca da série; após a fechada
      33,2% / 31,5%; **ganho da fechada 16,6 p.p. (IC 15,9–17,2) e 15,4 p.p. (14,8–16,1)**, acima do de 2025-26; final
      32,8% / 32,9%; final = melhor lance em 74% / 90%. Decomposição (80.765): todos 18,3 + 17,0 − 2,4; válidos
      16,2 + 15,5 + 1,2 = 32,9. Regressão (673 UASGs): β −25,7 e −23,2; licitantes −6,8 e −4,5; sigilo +4,9 e +4,4
      (p < 0,001); serviço n.s. Ganho por mês (todos) de 10,4 (2023-04, 224 itens) a 18,1 (2023-10). Marcas: líder sem
      lance fechado 27,3%, líder desclassificado 18,6%, reiniciada 5,8%, aberto isolado 5,1%, outlier 0,9%; fechado acima
      do aberto 6,4%. Disputas mais ralas que em 2025-26 (itens OK de Menor Preço com lance aberto): 5,95 fornecedores por
      item (8,5), 26% com algum desclassificado (37%), etapa fechada reiniciada em 6,5% (11%); não conferido PDF a PDF.
    - **Análise dos 14 meses em 1.8.0 (19/11/2026, com `--pncp-db`):** 2025-04 a 2026-02 e 2026-05 a 07; saída em
      `dados/analise_etapas/2025-04_a_2026-07/`. 572.333 itens (todos) e 506.766 (válidos), 32.334 compras, 1.905 UASGs.
      Aberta 19,5% / 19,5%; após a fechada 34,6% / 33,2%; **ganho da fechada 15,1 p.p. (IC 14,9–15,4) e 13,7 p.p.
      (13,5–14,0)**; ganho relativo 18,4% / 16,5%; final 34,0% / 34,1%; final = melhor lance em 70% / 93%. Decomposição
      (499.654): todos 22,3 + 15,8 − 4,1; válidos 19,6 + 13,8 + 0,7 = 34,1. Regressão (1.902 / 1.897 UASGs): β −24,4 e
      −21,4; licitantes −4,8 e −0,8 (p = 0,007); sigilo +2,0 (p = 0,001) e +1,4 (p = 0,011); serviço −1,2 (n.s.) e −2,4
      (p = 0,007). 2025-04: aberta 22,0, ganho 14,2 / 12,8 (o menor dos 14 meses); 2025-05: aberta 20,6, ganho 14,4 / 13,1.
      Ganho por mês (todos) entre 14,2 (2025-04) e 16,2 (2025-09); válidos entre 12,8 e 14,9. Marcas: líder sem lance
      fechado 29,9%, líder desclassificado 27,7%, reiniciada 10,0%, aberto isolado 5,3%, outlier 1,6%; fechado acima do
      aberto 8,9%.
    - **Análise dos 12 meses em 1.8.0 (19/11/2026, com `--pncp-db`):** 2025-06 a 2026-02 e 2026-05 a 07; saída em
      `dados/analise_etapas/2025-06_a_2026-07/`. 494.069 itens (todos) e 438.012 (válidos), 27.674 compras, 1.833 UASGs.
      Aberta 19,2% / 19,2%; após a fechada 34,5% / 33,0%; **ganho da fechada 15,3 p.p. (IC 15,0–15,5) e 13,9 p.p.
      (13,6–14,1)**; ganho relativo 18,6% / 16,6%; final 33,8% / 33,9%; final = melhor lance em 70% / 93%. Decomposição
      (431.974): todos 22,0 + 16,0 − 4,1; válidos 19,3 + 13,9 + 0,7 = 33,9. Regressão (1.831 / 1.828 UASGs): β −24,6 e
      −21,6; licitantes −4,9 e −0,9 (p = 0,004); sigilo +2,3 (p < 0,001) e +1,5 (p = 0,008, agora significativo também
      com os válidos); serviço −1,0 (n.s.) e −2,3 (p = 0,033). 2025-06: ganho 14,9 / 13,6; 2025-07: 16,1 / 14,6. Ganho
      por mês (todos) entre 14,5 (2025-12) e 16,2 (2025-09); válidos entre 13,1 e 14,9. Marcas: líder sem lance fechado
      29,8%, líder desclassificado 27,5%, reiniciada 9,9%, aberto isolado 5,3%, outlier 1,5%; fechado acima do aberto 8,7%.
    - **Análise dos 9 meses em 1.8.0 (18/11/2026, com `--pncp-db`):** 2025-09 a 2026-02 e 2026-05 a 07; saída em
      `dados/analise_etapas/2025-09_a_2026-07/`. 365.489 itens (todos) e 323.216 (válidos). Aberta 18,9% / 18,9%; após a
      fechada 34,1% / 32,7%; **ganho da fechada 15,3 p.p. (IC 15,0–15,5) e 13,9 p.p. (13,6–14,1)**; ganho relativo
      18,5% / 16,5%; final = melhor lance em 70% / 93%. Decomposição (319.078): todos 21,6 + 16,0 − 4,1; válidos
      19,0 + 13,9 + 0,7 = 33,6. Regressão (1.701 UASGs): β −24,6 e −21,4; licitantes −4,9 e −0,8 (p = 0,013); sigilo
      +1,5 (p = 0,03) e +0,8 (n.s.); serviço −1,6 (n.s.) e −3,2 (p = 0,012). 2025-09 sozinho: ganho de 16,2 / 14,9 p.p.,
      o maior dos 9 meses.
    - **Análise dos 8 meses em 1.8.0 (18/11/2026, com `--pncp-db`):** 2025-10, 11, 12, 2026-01, 02, 05, 06 e 07 da base
      nova; saída em `dados/analise_etapas/2025-10_a_2026-07/`. 314.257 itens com todos os fornecedores e 277.704 só com
      os válidos. Aberta 19,0% / 18,9%; após a fechada 34,1% / 32,6%; **ganho da fechada 15,1 p.p. (IC 14,8–15,4) e
      13,7 p.p. (13,4–14,0)**; ganho relativo 18,4% / 16,3%; final = melhor lance em 70% / 93%. Decomposição (274.302
      itens): todos 21,7 + 15,8 − 4,1; válidos 19,0 + 13,7 + 0,7 = 33,4. Regressão (1.633 UASGs): β −24,4 e −21,2;
      licitantes −4,9 e −0,8 (p = 0,02); sigilo n.s. (+1,3, p = 0,10; +0,6); serviço −2,2 (n.s.) e −3,9 (p = 0,005).
      Ganho por mês (todos), entre 14,5 (2025-12) e 15,7 (2025-10); só válidos, entre 13,1 e 14,5. Isso cumpre o
      "repetir com `--pncp-db` e juntar" da análise da segunda máquina.
    - **Análise 2025-11 + 2026-02 (18/11/2026):** `analise_etapas.py --db dados/extracao/aberto-fechado_20261118.db --meses 2025-11 2026-02 --pncp-db ../dados/pncp.db`
      (saída em `dados/analise_etapas/2025-11_2026-02/`). 78.273 itens com todos os fornecedores e 68.931 só com os válidos.
      Ganho da fechada: 15,2 p.p. (todos) e 13,7 p.p. (válidos); β −24,4 e −21,1. A moderação pelo nº de licitantes
      (−4,7) some com só os válidos (−0,5, n.s.); sigilo e serviço n.s. Em 2025-11 sozinho: 15,5 e 14,0 p.p.; fevereiro
      igual à análise anterior.
    - **Feito (18/11/2026, segunda máquina):** 2025-12, 2026-01, 05, 06 e 07 extraídos com o parser 1.8.0 em
      `dados/extracao/aberto-fechado_2025-12_a_2026-07.db` (225.471 itens; OK 225.324, REVISAR 147). Colunas anteriores
      idênticas às da 1.7.2 nos meses de 2026 (ver [07, histórico](07-metodologia-de-extracao.md)).
    - **Análise 2025-12, 2026-01, 05, 06 e 07 (18/11/2026, segunda máquina):**
      `analise_etapas.py --db dados/extracao/aberto-fechado_2025-12_a_2026-07.db`, **sem `--pncp-db`** (o `pncp.db` não
      está nessa máquina: a regressão não tem sigilo nem serviço). Saída em `dados/analise_etapas/2025-12_a_2026-07/`.
      207.945 itens com todos os fornecedores e 183.786 só com os válidos. Aberta 19,1% / 18,9%; após a fechada 34,1% /
      32,4%; ganho da fechada 15,0 p.p. (IC 14,6–15,4) e 13,5 p.p. (13,1–13,8); final 33,2% / 33,3%. Decomposição
      (181.283 itens): todos 21,8 + 15,7 − 4,2; válidos 19,1 + 13,5 + 0,7. β −24,3 e −20,9; moderação pelo nº de
      licitantes −5,2 e −1,1 (p = 0,007, ainda significativa só com os válidos, ao contrário de 2025-11 + 2026-02).
      Ganho por mês (todos / válidos): 12: 14,5 / 13,2; 01: 15,2 / 14,1; 05: 15,0 / 13,2; 06: 15,2 / 13,8;
      07: 15,2 / 13,2. Marcas: líder da aberta sem lance fechado 30%, líder desclassificado 28%, etapa reiniciada 10%,
      aberto isolado 5%, fechado outlier 1%; fechado acima do aberto 8% (17.310 itens, todos com o líder sem lance
      fechado). Valor final = melhor lance da disputa em 70% (todos) e 93% (válidos). Falta repetir com `--pncp-db` e
      juntar com a base da outra máquina (`--db` repetido).
    - **Falta:** trazer de volta a `dados/filtrados/` os PDFs de 2026-03, 04 e 08 (ausentes em 18/11/2026) e rodar
      `python -m extrator_homologacao dados/filtrados/aberto-fechado_<mês>/relatorios --saida dados/extracao/aberto-fechado_<mês>.xlsx --db dados/extracao/aberto-fechado_2026-08.db --workers 7 --sem-separar`
      para cada mês (a versão nova invalida o cache; não precisa de `--reprocessar`). Depois, rodar
      `python analise_etapas.py --db dados/extracao/aberto-fechado_2026-08.db --pncp-db ../dados/pncp.db` com todos os
      meses em 1.8.0. Fazer o mesmo para 2026-01 e os meses de 2025 ao extraí-los (cada máquina com o seu banco).
    - **Primeiros números (fevereiro, 34.436 itens OK de Menor Preço):** nos 2.726 com fechado acima do aberto, o líder da
      aberta nunca deu lance fechado; em 1.560 deles o líder foi desclassificado e em 830 houve reinício. O líder foi
      desclassificado em 29% dos itens. Lance aberto isolado (< 50% do outro fornecedor): 1.837 itens, 1.109 com o líder
      desclassificado. Só com fornecedores válidos, o valor final é o melhor lance da disputa em 92,0% dos itens (69,8%
      com todos), fica acima em 0,1% e abaixo (negociação) em 7,8%.
15. **Termos de homologação só com o chat (2025-06).** Na extração de 2025-06 (19/11/2026, `dados/extracao/junho2025.db`,
    segunda máquina), 1.465 PDFs de 49 compras saíram como "nenhum bloco de item encontrado no relatório" e não foram
    gravados no banco (nos meses de 2025-09 em diante eram ~100 por mês). São termos de homologação que trazem só o chat
    da compra (ex.: `90012-2024_16008205900122024`, 270 PDFs, compra de 2024 homologada em 2025). Falta ver se o zip
    traz outro relatório com o item (termo de julgamento) e ensinar o `selecao.py` ou o parser a usá-lo.
    - Em 2025-08 (19/11/2026, esta máquina): 315 PDFs de 14 compras com o mesmo motivo, a maior
      `90025-2024_92796905900252024` (179 PDFs).
    - Em 2025-05 (19/11/2026): 2.040 PDFs de 65 compras, a maior `90055-2024_98991305900552024` (469 PDFs); em 2025-04:
      1.698 PDFs de 88 compras, a maior `90008-2024_78270005900082024` (186). São quase todo o REVISAR desses meses
      (5,5% e 5,2% dos PDFs, contra 1,5% em 2025-08); as três maiores de cada mês são compras de 2024.
    - Em 2025-03: 2.991 PDFs de 133 compras (7,6% dos PDFs), a maior `90023-2024_78882005900232024` (319 PDFs).
    - **Provável causa (19/11/2026):** nos PDFs de 2023, o mesmo motivo vinha do **layout antigo** (termos emitidos até
      fev/2025), lido desde o parser 1.9.0 ([04 §4.1](04-formato-dos-relatorios.md)): o bloco do item existe, mas fora
      da ordem de leitura, e o parser via só o chat da compra. Estes PDFs são de compras de 2024 e devem ser do mesmo
      layout. **Próximo passo:** reextrair 2025-03 a 2025-08 com o parser 1.9.0 na máquina que tem os PDFs (não estão
      nesta) e conferir se os itens passam a ser gravados.
16. **Download e extração dos pregões Fechado-Aberto (2023-04 a 2026-10).** Pedido do usuário em 20/11/2026. A amostra usa
    a mesma seleção do Aberto-Fechado: item principal homologado, mês da `data_resultado`, compra com `id_compra`. São
    **1.479 compras** (1.415 Pregão Eletrônico e 64 Presencial), 1.576 compra-mês em 42 meses e 24.749 itens homologados.
    Ficam de fora 4.788 compras Fechado-Aberto de outras plataformas (`fonte = 'pncp'`, sem `id_compra`). Lista em
    `registro/compras_fechado-aberto/`; download com `baixar_manual.py --modo fechado-aberto`; passo a passo em
    [09](09-download-fechado-aberto.md). **Próximos passos:** (a) baixar (dividido entre máquinas com `--parte k/n`);
    (b) testar o parser numa amostra de termos Fechado-Aberto, em que a etapa fechada vem antes da aberta, e só depois
    extrair num banco próprio; (c) decidir se os presenciais entram na análise.
    - **Feito (20/11/2026, segunda máquina):** (a) download concluído com 3 navegadores: 1.204 das 1.479 compras com
      termos (190 zip sem termos, 65 não encontradas no site, 19 sem a opção, 1 acesso não autorizado); 22.220 PDFs em
      `dados/filtrados/fechado-aberto_<mês>/` (só nesta máquina). Detalhe no histórico de [07](07-metodologia-de-extracao.md).
    - **Feito (20/11/2026):** (b) parser 1.10.0 com a regra do Fechado-Aberto (etapa fechada = `Valor proposta`;
      aberta = lances da tabela mais as propostas), testado em 50 compras (1.494 PDFs; OK 1.493) e conferido pelo texto
      em todos os 1.359 itens com valor ([07 §6](07-metodologia-de-extracao.md)). O Aberto-Fechado não muda.
      Extraídas as 1.204 compras (22.220 PDFs; OK 22.197, REVISAR 21) em
      `dados/extracao/fechado-aberto_2023-05_a_2026-10.db`, 22.218 itens, etapas preenchidas em 21.537.
      **Feito (20/11/2026):** `analise_etapas.py --modo fechado-aberto` (ordem fechada → aberta; o AF sai idêntico).
      Primeira rodada, 41 meses, sem `--pncp-db`: 20.177 itens (todos) / 17.470 (válidos), 1.149 compras; fechada
      15,9% / 15,8%, **ganho da aberta 9,9 p.p. (IC 9,0–10,9) / 10,5 p.p. (9,5–11,6)**, final 27,8% / 27,9%
      (detalhe em [07](07-metodologia-de-extracao.md)).
    - **Feito (20/11/2026 22:10, primeira máquina):** o Fechado-Aberto (1.10.0) foi juntado à base
      `aberto-fechado_parser-1.9.1.db` por decisão do usuário (tabela de decisões). A análise foi refeita sobre essa base, e a
      rodada sem `--pncp-db` reproduz exatamente os números acima. **Com `--pncp-db`** (`dados/analise_etapas/fechado-aberto_2023-05_a_2026-10/`;
      19.681 / 17.042 itens ligados, 97,5%): médias iguais; regressão `A (etapa aberta)` −14,6 (EP 0,69) / −15,3 (0,71);
      licitantes −5,1 / −4,0 (p ≤ 0,001); **sigiloso +5,0 (p < 0,001) / +2,8 (p = 0,042)**, ou seja, a aberta ganha menos
      quando o orçamento é sigiloso; serviço +1,5 / +1,5 (n.s.). **Falta:** decidir (c).
    - **Refeito (22/11/2026) com a regra do primeiro mês do resultado** (2.752 itens mudam de mês; a rodada anterior foi para
      `fechado-aberto_2023-05_a_2026-10_mes-da-pasta/`). Médias e `A (etapa aberta)` iguais (−14,6 / −15,3). Interações:
      licitantes −5,1 / −4,1 (p ≤ 0,001); **sigiloso +4,6 (p = 0,001) / +2,4 (p = 0,064)**, ou seja, na medida dos válidos o
      sigilo deixa de ser significativo a 5% (era p = 0,042); serviço +1,6 / +1,7 (n.s.).

17. **CATMAT ausente na API Dados Abertos depois de 2026-04-17** (achado da cesta padronizada, 24/11/2026,
    [`analises/cesta_padronizada_20261124/`](../analises/cesta_padronizada_20261124/relatorio.md)). Desde meados de abril de
    2026 os itens vêm sem `codItemCatalogo`, `codigoPdm`, `codigoClasse`, `nomePdm` e `descricaodetalhada`, no banco, nos
    CSVs e nos JSONs de `dados/brutos/`. O esquema dos arquivos não mudou, e a `descricaoResumida` passou a ter texto livre.
    De 2026-05 a 2026-10 são cerca de 900 mil itens de material sem código, que nenhuma análise por CATMAT consegue usar.
    **Falta:** descobrir se a API mudou de vez ou se uma nova coleta (outro endpoint ou o catálogo do PNCP) recupera o código.
18. **Cesta padronizada: priorizar a revisão humana.** A cesta candidata tem 16.248 produtos (A 10.424, B 5.824); a cesta
    validada está vazia até a revisão (`validar_revisao.py`). Antes de qualquer análise de preços, falta decidir e registrar
    como priorizar a revisão (por exemplo, a classe A do cenário rigoroso, com 6.216 famílias) e se haverá um período de
    formação para uma cesta causal.
    - **25/11/2026 — priorização decidida e auditoria automática feita**
      ([`analises/validacao_tecnica_cesta_20261125/`](../analises/validacao_tecnica_cesta_20261125/relatorio.md)).
      - **Priorização:** P1 = A ∩ rigoroso (4.122), depois P2–P4, ordenados por compras.
      - **Auditoria do P1:** cobriu 100% das 8.324 descrições. Resultado: 96,5% sem divergência no texto do catálogo,
        143 a examinar e 1 conflito objetivo (desmembrável).
      - **Formulários:** prontos para o piloto (100) e para todo o P1, com dupla revisão e fonte documental obrigatória.
      - **Falta:**
        1. cadastrar os revisores;
        2. revisar o piloto e depois o P1;
        3. rodar `executar.py concluir --exigir-dupla-revisao`.
      - **Estado:** nenhum produto aprovado; `cesta_validada.csv` não existe.
    - **25/11/2026 — validação automática (validador 2.0.0, sem revisão humana)**
      ([`saidas/auto_P1_20261125/`](../analises/validacao_tecnica_cesta_20261125/saidas/auto_P1_20261125/conclusao.md)).
      - **Famílias:** S1 de catálogo 3.065; S2 com ressalva 107; inconclusivos 949; CP1860 desmembrado.
      - **Itens:** 36 validados individualmente pelo TR ou edital.
      - **Decisão:** S1 é equivalência de catálogo, não conformidade das compras. O leitor do estudo econométrico ainda
        exige `cesta_validada.csv` (revisão humana).
      - **Falta:**
        1. configuração própria no estudo para usar a integração automática, declarando se é por catálogo ou por item;
        2. ampliar a amostra documental e acrescentar OCR, para aumentar o S4;
        3. revisar as marcas de risco herdadas da auditoria 1.2.0, que são ruidosas e responsáveis por parte dos inconclusivos.
    - **25/11/2026 — rodada econométrica exploratória sobre a S1**
      ([`analises/efeito_modos_cesta_auto_S1_20261125/`](../analises/efeito_modos_cesta_auto_S1_20261125/conclusao.md)).
      - **Resultado:** E3 −5,1 lp; E7 −2,2 lp; dCDH −6,5 lp, sem significância após Holm.
      - **Identificação:** os placebos pré-troca continuam falhando e o HonestDiD inclui zero; as estimativas são sensíveis
        à ponderação e à composição de produtos.
      - **Decisão:** a heterogeneidade técnica não era o obstáculo à identificação.
      - **Robustez da P1:** interrompida por memória e depois reexecutada; as 14 referências ficam estáveis (−5,75 a −5,50 lp).
19. **Efeito A × AF na cesta padronizada (25/11/2026, exploratório)**
    ([`analises/efeito_modos_cesta_padronizada_20261124/`](../analises/efeito_modos_cesta_padronizada_20261124/conclusao.md)).
    - **Amostra:** sem produtos aprovados, tudo foi estimado sobre a cesta candidata e é exploratório.
    - **Associação (E3):** −6,0 lp.
    - **Estudo de eventos (dCDH):** −4,6 lp, IC95 [−9,2; −0,0], mas o placebo pré-troca falha (+21 lp no abandono).
    - **HonestDiD:** os intervalos robustos incluem zero.
    - **Falta, nesta ordem:**
      1. aprovar produtos (pendência 18);
      2. refazer o estudo com a amostra principal, que o código já suporta;
      3. ampliar os pré-períodos;
      4. investigar a seleção das trocas (reversão à média antes do abandono).
    - **25/11/2026 — risk-set matching + DiD na S1**
      ([`analises/risk_set_matching_s1_20261125/`](../analises/risk_set_matching_s1_20261125/conclusao.md); sem commit).
      - **Desenho:** regimes trimestrais inequívocos; pareamento por evento (M0 institucional, M1 com preços de formação,
        PS de mudança, PSM); placebo reservado em t0−2 → t0−1; peso igual por evento; protocolo congelado antes dos
        desfechos.
      - **Resultado:** o desenho **não tem suporte**. Dos 309 eventos inequívocos da janela, 9 têm histórico suficiente,
        4 são pareados e balanceados (todos adoções) e só 2 têm desfecho em t0. A insuficiência foi declarada antes da
        Fase II; as estimativas (+16 lp, IC ±70) são descritivas.
      - **Por quê:** 10% dos trimestres misturam os modos, só 53% dos UASG-trimestres com compras têm índice S1 e as
        cestas mudam quase inteiramente (C2 e C3 não estimáveis).
      - **Decisão:** o matching não resolveu a endogeneidade nem melhorou a identificação.
      - **Próximo passo (se houver):** pré-registrar um desfecho de maior cobertura e/ou períodos semestrais. Pela tabela
        de viabilidade, a ordem de grandeza é de dezenas de eventos com placebo.
    - **25/11/2026 — associação com efeitos fixos na S1 (M1–M5)**
      ([`analises/associacao_modos_s1_fe_20261125/`](../analises/associacao_modos_s1_fe_20261125/conclusao.md); sem commit).
      - **Amostra:** compra × produto, sem filtro A1.
      - **Resultado:** M1 (UF × produto × trimestre + CNPJ) −4,65 lp; M2 −4,96; M3 −6,25 (3,4 órgãos efetivos); M4 −4,24
        (WCR p = 0,19; sem o Exército, −1,9); M5 +1,5 com 301 compras (na mesma amostra, M1 ≈ 0).
      - **Inferência:** nenhum modelo tem significância robusta (G* < 20).
      - **Decisão:** a associação de −4% a −6% é estável no controle por órgão; as comparações dentro do órgão ou da UASG
        dependem de pouquíssimas instituições. Associação condicional, não causal.

    - **26/11/2026 — efeito do orçamento sigiloso × aberto**
      ([`analises/efeito_sigilo_20261126/`](../analises/efeito_sigilo_20261126/conclusao.md); sem commit).
      - **Decisão de dados:** só `fonte = 'dados_abertos'`. No PNCP das demais plataformas, a flag de sigilo é zerada
        quando o sigilo cai, e os sigilosos aparecem com estimado 0.
      - **Resultado:** o preço relativo (mediana leave-out por produto × ano) não muda (D2 M3 −0,1; M4 +0,5; Holm 1). O
        desconto sobre o estimado é maior (+3,9 em M3), mas é artefato do estimado mais alto (V1). O sigilo aumenta os
        fracassados (+1,3 a +3,7 p.p.) e reduz os desertos (≈ −1,2 p.p.) e as homologações (−2,6 p.p. em M4).
      - **Decisão:** não usar "desconto sobre o estimado" para comparar sigilo; o efeito do sigilo é no processo, não no
        preço.
      - **Próximo passo (se houver):** teste confirmatório da redução de preço nos produtos com ≥ 20 CNPJs (−2,6 lp,
        exploratório) e custo administrativo dos fracassados (republicações).

## Questões em aberto

- **17/11/2026 — comparação anual por sigilo concluída:** [testes e documentação versionados](08-testes-medias-precos.md), com 30 especificações, seis testes principais, Holm e bootstrap complementar. O desconto dos sigilosos utiliza apenas estimados positivos disponíveis no snapshot. Resultados e limitações não identificam efeito causal. A auditoria dos índices extremos continua pendente de documentação física do fornecimento.

- **17/11/2026 — testes de médias concluídos:** [relatório e arquivos](../analises/testes_medias_20261117/relatorio_completo.md). Log do preço: associação negativa no teste principal, com sensibilidade à inferência; desconto e razão preço/mediana sem diferença significativa no principal após Holm. A razão em nível é dominada por extremos confirmados no cadastro, ainda sem certificação de equivalência física. Prioridade de auditoria: CATMAT 268493, item `id=1114157`, preço registrado 16.100, quantidade 1 e apresentação COMPRIMIDO versus mediana 0,068; não corrigido por conjectura. Banco preservado; testes não identificam efeito causal.

- **21/11/2026 — desfecho por modo de disputa concluído:** [relatório](../analises/desfecho_modos_20261121/relatorio.md), com protocolo prévio. Compras.gov.br, Pregão Eletrônico de 2023-01 a 2026-06 (5,08 milhões de itens decididos, 263 mil compras). Quatro especificações (bruta; controles; + UASG, a principal; UASG × CATMAT × ano), erro-padrão agrupado por CNPJ e CATMAT, Holm sobre 10 testes. Aberto-Fechado × Aberto: nenhuma diferença significativa em fracasso, deserção ou homologação da compra; a diferença bruta (AF com mais fracasso) vem dos órgãos que usam cada modo. Fechado-Aberto: compras com 5,2 p.p. menos chance de homologar todos os itens (IC95 −8,0 a −2,5; p Holm 0,002), sem diferença por item; compatível com compras FA maiores (24 itens contra 19). Resultados associativos.

- **21/11/2026 — uso dos modos Aberto-Fechado e Fechado-Aberto concluído:** [relatório](../analises/uso_modos_20261121/relatorio.md), com protocolo prévio. Todas as plataformas, nov/2022 a out/2026 (1,07 milhão de compras, 35 mil unidades). Uso estável: AF em ~37% das compras do Compras.gov.br e ~21% nas outras, sem tendência significativa depois de Holm (no Compras.gov.br a queda de 2023 para 2025 vem da entrada de unidades novas). Só a queda do FA no Compras.gov.br passa em Holm (−0,25 p.p./ano dentro da unidade; p Holm 0,02); nas outras plataformas o FA sobe por causa da Agili Software (municípios de MT, 93–98% FA, 34% das compras FA da base). **A unidade explica 82–84% da escolha do AF**; a categoria do objeto, 2%, e quase nada além da unidade; 49% das unidades do Compras.gov.br quase nunca usam AF e 23% usam quase sempre. Implicações para o projeto: (a) comparar modos sem controlar a unidade mistura o modo com quem o usa; (b) o pareamento UASG × item só usa as unidades com os dois modos (28% com uso misto de fato), o que pesa na questão de representatividade abaixo; (c) 2023 tem poucas compras no Compras.gov.br (transição para a Lei 14.133) e não se compara diretamente com os anos seguintes.

- **05/12/2026 — extração do Aberto (2024-01 a 2026-04) concluída com o `extrator_pregoes` 2.1.0 (o `integrity_check` do banco inteiro foi interrompido após mais de 12 h; integridade não confirmada, só as revisões mês a mês):** 28 meses lidos de `D:\PNCP_aberto\filtrados\` e gravados em `D:\aberto_parser-2.1.0.db` (banco novo, separado do AF 1.9.1; `itens` com as colunas do banco AF mais as novas, mais `licitantes` e `lances`; **a junção com a base do Aberto-Fechado e do Fechado-Aberto ainda não foi testada**). Detalhes do método e das armadilhas (Excel estoura em 1.048.576 linhas; guarda `__main__` no Windows; revisão por índice) na linha de 05/12/2026 do histórico de [07](07-metodologia-de-extracao.md). Pendências antes de usar a base: (a) **2025-06:** 26 itens "Aberto/Fechado" (UASG 984123, pregão 97011/2025) na pasta do Aberto, que podem duplicar a base do AF; (b) **2024-05:** 76 itens (UASG 987693, pregão 90018/2024) com tabela de lances não reconhecida, em REVISAR; (c) PDFs sem item no banco (0 a 26 por mês) e itens não desertos sem licitantes (0 a 76 por mês) ainda não diagnosticados mês a mês; só 2024-05 e 2025-06 foram; (d) 2026-05 em diante não foi extraído (download do Aberto vai até 2026-04).

- Proposta inicial de fornecedor depois inabilitado deve definir o melhor lance aberto? Em Fortaleza
  90119/2025, item 1, ela dá 0,53 contra 0,74 dos lances, e o `ganho_fechada` zera.
- Quanto do desconto do AF vem da etapa fechada (ganho médio da fechada sobre a aberta)?
- O efeito Aberto vs AF difere entre material e serviço, e por esfera?
- A amostra com PDF (órgãos que publicam ou zips baixados à mão) é representativa da base nacional?
