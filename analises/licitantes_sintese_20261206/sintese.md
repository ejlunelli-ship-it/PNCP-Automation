# Síntese: número de licitantes no estudo A × AF (06/12/2026)

Protocolo: `../licitantes_cobertura_protocolo_20261205/protocolo.md` (commit f2e4b34, antes de qualquer estimativa).
Resultados: P1 `../p1_entrada_20261206/`, P2 `../p2_matching_20261206/`, P3 `../p3_exploratorio_20261206/` (commits 9da996c e b2d7db6).
Este documento não estima nada novo; consolida e separa o que tem inferência minimamente informativa do que é descritivo ou exploratório.

## 1. Resposta curta
- **O número de licitantes não ajuda a explicar o efeito do modo de disputa nos dados disponíveis, e o AF não tem efeito detectável sobre a entrada.**
  O único teste com inferência razoável (P1) não acha mudança de entrada (+3,6 log-pontos, p = 0,20) e só exclui efeitos maiores que ~9 lp.
- Nos matchings anuais, controlar licitantes muda o coeficiente do AF em no máximo ~0,6 pp, mas são ~2 a 3 órgãos efetivos: não sustenta conclusão.
- **Licitantes continua sem entrar como controle de preço** (é mediador); só como desfecho (P1), sensibilidade em amostra comum (P2) e análise de seleção (P3).

## 2. Classificação dos resultados
| Teste | Natureza | Informação para inferência | Leitura |
|---|---|---|---|
| P1 entrada no estudo de eventos | Confirmatório (pré-registrado) | 119 eventos, 60 CNPJs, 18,5 efetivos (< 20 da regra G*; AF→A isolado 13,4) | Sem evidência de mudança; MDE ≈ 9,6 lp |
| P2 matching anual com licitantes | Descritivo | 1,6 a 3,0 órgãos efetivos | Só mostra a ordem de grandeza da parte do contraste ligada a licitantes |
| P3 seleção, IPW, cobertura, mediação | Exploratório | Sem regra de decisão | Apoia a leitura de P1 e P2; não é teste |

## 3. P1: entrada (confirmatório)
- Gate atendido (≥ 90 eventos, ≥ 45 CNPJs, ≥ 15 efetivos): 119 / 60 / 18,5 (A→AF 59 eventos, 41 CNPJs, 20,4 efetivos; AF→A 60, 35, 13,4).
- Efeito do AF em ln(licitantes): **+3,6 lp** (EP 2,7; p WCR 0,20; IC95 [−2,1; +9,0]; aleatorização p 0,49). Pesos iguais: +3,7 lp (p 0,35).
  Por sentido: A→AF +1,0 (p 0,84); AF→A −5,6 (p 0,089; não resiste à leitura conjunta, tratar como descritivo).
- Falsificação (regra p ≥ 0,10): F1 pré-tendência 0,115 (passa por pouco; só o bin b−2, n = 81); F2 simetria 0,48; F4 placebo no tempo 0,86;
  placebo ln(itens por compra) 0,97. Secundários (1 licitante, ≤ 2, mediana, máximo): nenhum significativo (Holm ≥ 0,62).
- Leitura (b) do protocolo: sem evidência de mudança de entrada. Um resultado nulo só exclui efeitos maiores que o MDE (~9,6 lp ≈ 9–10%).

## 4. P2: matching anual (descritivo)
(a) reproduz 17/11 exatamente. Coeficiente do AF em log P:
| Estrato | (a) completa | (b) amostra comum | (d) + ln licitantes | (b) − (d) [IC95 bootstrap] | Órgãos efetivos |
|---|---|---|---|---|---|
| Principal, sigilo 0 | −0,0351 | −0,0357 | −0,0329 | −0,003 [−0,006; +0,007] | 1,6 |
| Principal, sigilo 1 | −0,0733 | −0,0674 | −0,0612 | −0,006 [−0,010; +0,003] | 2,5 |
| Simples, sigilo 0 | −0,0135 | −0,0239 | −0,0250 | +0,001 [−0,007; +0,017] | 2,0 |
| Simples, sigilo 1 | −0,0439 | −0,0362 | −0,0354 | −0,001 [−0,006; +0,014] | 3,0 |
- Mudar a amostra ((a) − (b)) move o coeficiente entre −0,8 e +1,0 pp. Controlar licitantes, entre 0,1 e 0,6 pp, no sentido de atenuar.
- Faixas de licitantes (c) encolhem muito a amostra; a referência na mesma amostra (b′) difere de (c) em menos de 0,3 pp.
- Nada disso é inferência: o contrafactual por órgão depende de 2 a 3 órgãos.

## 5. P3: exploratório
- **Seleção.** Cobertura de licitantes 86–91% (A) e 83–95% (AF) nos itens do matching; 83,5% (A) e 85,5% (AF) nas compras de P1.
  Têm licitantes mais compras com exclusividade, com sigilo e, no AF, medicamentos. Diferenças padronizadas de até ~0,3 (0,46 em exclusividade no AF).
- **Cobertura pré/pós.** A troca de modo não muda a cobertura (DiD −0,07 pp, p = 0,97). Cota informal de viés por seleção ~0,2 lp
  (não são limites de Lee, que não foram implementados).
- **IPW.** P2: ≤ 0,3 pp. P1, **na mesma amostra de 107 eventos**: +3,9 lp sem IPW (p 0,165) e +4,6 lp com IPW (p 0,106). A diferença (0,7 lp) é pequena
  diante do EP (2,8). As leituras de 119 versus 107 eventos não são comparáveis (o IPW aplica o corte de compras a contagens ponderadas).
- **Mediação (P2, linear).** Parte mediada por licitantes (b − d = primeiro estágio × γ): 7,7% e 9,3% no principal, −4,5% e 2,3% no simples. Só o principal
  sigilo 1 tem primeiro estágio claramente positivo (+0,044, EP 0,018). A maior parte do coeficiente de preço fica fora do número de licitantes.
- **Competição esperada pré-tratamento.** Cobertura de história no matching: 85–91% dos itens têm item anterior do mesmo produto e órgão na amostra.
  **A divisão de P1 por competição pré (média pré do próprio desfecho) está descartada como evidência:** gera reversão à média mecânica
  (A→AF +18 lp na baixa e −19 na alta competição). Os números ficam em `resultados_p3.json` só por transparência; não interpretar.

## 6. Limitações e pendências
- **Conferência manual de 30 PDFs por modo (equivalência da contagem): NÃO feita.** A auditoria automática só compara o Aberto com ele mesmo (100% iguais
  em 48.687 itens) e a distribuição A × AF é igual (média 7,07 e 7,09). Se a definição de proponente diferir entre os modos, P1 mede essa diferença.
  É a pendência mais importante antes de usar P1 como evidência final.
- Inferência de P1 com 18,5 CNPJs efetivos (< 20); AF→A isolado abaixo de 15.
- Amostra de controles da cobertura cobre só 2024–2026; eventos de 2023 entram só onde há extração (2023-04 em diante).
- Seguem abertos: 2.159 compras sem linha no registro; zips sem termos; `integrity_check` do banco de 85 GB não confirmado.
- P1 usa a população com índice de preço (a do gate); compras sem índice não entram.

## 7. Próximos passos sugeridos (não executados)
1. Conferir à mão 30 PDFs por modo (contagem de propostas) e registrar o resultado aqui.
2. Rodar o `integrity_check` do banco de 85 GB antes de qualquer republicação.
3. Se P1 for citado, citar junto o MDE e a regra G*.
