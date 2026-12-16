# Efeitos isolados: SRP, sigilo e licitantes

Status: **execucao_consolidada_com_ressalvas**. Consolidação: 2026-12-16T13:01:33.965719.

## Resultado principal

SRP e sigilo não apresentam diferença estatisticamente significativa no preço relativo D2 nos modelos M3 e M4. A ausência de significância não demonstra equivalência. Mais licitantes se associam a preços relativos menores. Os resultados são associações condicionais, sem identificação causal.

M3 controla produto × ano, UF × mês e UASG; M4 compara dentro de UASG × produto, com efeitos de mês. D1 é 100 ln(estimado/preço), D2 é 100 ln(preço/benchmark de outros CNPJs). O coeficiente de licitantes refere-se a uma unidade de ln(licitantes), não a um participante adicional. Homologação está em proporção nas tabelas; multiplicar coeficiente e intervalo por 100 para pontos percentuais.

| fator | y | modelo | obs | beta | ep | ic_inf | ic_sup | p_holm_cr1 | p_holm_wcr | clusters_efetivos |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| SRP | D1 | M3 | 3.188e+06 | 1.136 | 0.4529 | 0.2477 | 2.024 | 0.06104 | 0.075 | 151 |
| SRP | D1 | M4 | 1.864e+06 | 2.025 | 0.9458 | 0.1705 | 3.88 | 0.1294 | 0.132 | 90.16 |
| SRP | D2 | M3 | 2.246e+06 | -0.7483 | 0.8404 | -2.396 | 0.8996 | 0.7741 | 0.894 | 163.5 |
| SRP | D2 | M4 | 1.219e+06 | 0.05573 | 1.331 | -2.554 | 2.666 | 0.9666 | 0.97 | 98.47 |
| SRP | homol | M3 | 3.844e+06 | -0.02123 | 0.005332 | -0.03169 | -0.01078 | 0.0004221 | 0.006 | 141.4 |
| SRP | homol | M4 | 2.404e+06 | -0.01128 | 0.009968 | -0.03083 | 0.00827 | 0.7741 | 0.894 | 84.93 |
| Sigilo | D1 | M3 | 3.188e+06 | 3.951 | 0.9454 | 2.097 | 5.805 | 0.000182 | 0.006 | 40.67 |
| Sigilo | D1 | M4 | 1.864e+06 | 1.092 | 0.9775 | -0.8253 | 3.009 | 1 | 1 | 13.83 |
| Sigilo | D2 | M3 | 2.246e+06 | -0.07067 | 1.011 | -2.052 | 1.911 | 1 | 1 | 40.38 |
| Sigilo | D2 | M4 | 1.219e+06 | 0.4819 | 0.8456 | -1.176 | 2.14 | 1 | 1 | 11.98 |
| Sigilo | homol | M3 | 3.844e+06 | -0.0002363 | 0.005842 | -0.01169 | 0.01122 | 1 | 1 | 43.66 |
| Sigilo | homol | M4 | 2.404e+06 | -0.02552 | 0.00781 | -0.04084 | -0.01021 | 0.005492 | 0.035 | 17.16 |
| Licitantes | D1 | M3 | 2.319e+06 | 28.71 | 1.098 | 26.56 | 30.86 | 1.43e-131 | 0.004 | 30.32 |
| Licitantes | D1 | M4 | 1.29e+06 | 30.11 | 1.474 | 27.22 | 33 | 2.746e-83 | 0.004 | 23.08 |
| Licitantes | D2 | M3 | 1.685e+06 | -11.92 | 0.6393 | -13.18 | -10.67 | 6.819e-72 | 0.004 | 30.62 |
| Licitantes | D2 | M4 | 8.612e+05 | -13.13 | 1.086 | -15.26 | -11 | 2.02e-32 | 0.004 | 23.77 |

## Interpretação

Para SRP, D2 é −0,75 pontos log em M3 e +0,06 em M4. A associação com homologação é −2,12 p.p. em M3, mas −1,13 p.p., sem significância, em M4. O placebo V1 positivo indica diferenças no orçamento estimado; desconto sobre o estimado não deve ser interpretado diretamente como economia causada pelo SRP.

Para sigilo, D2 é −0,07 em M3 e +0,48 em M4. M4 depende de cerca de 12 clusters efetivos no preço e 17 no processo, abaixo do mínimo 20 definido pelo protocolo. O desconto maior em M3 não se traduz em preço relativo menor.

Para licitantes, D2 é −11,92 em M3 e −13,13 em M4: dobrar a contagem corresponde a associações de aproximadamente −7,9% e −8,7% no preço relativo, respectivamente. Isso não demonstra o efeito de uma intervenção que atraia participantes. V1 positivo, seleção dos itens com PDF e endogeneidade da participação impedem essa interpretação.

## Amostra

| ms | etapa | itens | sigilosos | srp |
| --- | --- | --- | --- | --- |
| M | itens dados_abertos, registro_principal = 1 | 6380378 | 1381691 | 4653210 |
| M | com catálogo, sigilo, SRP, modo e data conhecidos | 4472789 | 995958 | 3399252 |
| M | com licitantes (parser 2.1.0) | 2998129 | 703059 | 2356317 |
| M | decididos (homologado, deserto ou fracassado) | 4108329 | 913206 | 3127558 |
| M | homologados, Menor preço | 3448498 | 714977 | 2622659 |
| M | valor homologado > 0 | 3447676 | 714673 | 2622006 |
| M | preço com D2 (suporte do benchmark e corte) | 2252729 | 452131 | 1703939 |
| M | preço com D1 (estimado > 0 e corte) | 3406441 | 693455 | 2586954 |
| S | itens dados_abertos, registro_principal = 1 | 6380378 | 1381691 | 4653210 |
| S | com catálogo, sigilo, SRP, modo e data conhecidos | 529541 | 72073 | 310509 |
| S | com licitantes (parser 2.1.0) | 168228 | 21993 | 100698 |
| S | decididos (homologado, deserto ou fracassado) | 490023 | 65640 | 289764 |
| S | homologados, Menor preço | 451730 | 60047 | 266221 |
| S | valor homologado > 0 | 451645 | 60047 | 266208 |
| S | preço com D2 (suporte do benchmark e corte) | 288698 | 34444 | 179109 |
| S | preço com D1 (estimado > 0 e corte) | 443599 | 58205 | 262052 |

A primeira linha de cada material/serviço no funil repete o universo extraído; não somar essas linhas. As amostras variam entre desfechos e modelos, inclusive pela retirada de singletons.

## Limitações verificadas na consolidação

- O protocolo contém duas descrições conflitantes dos controles: os modelos principais de SRP/sigilo não controlam licitantes. O bloco L apresenta a comparação com e sem esse mediador na mesma amostra.
- O código rotula regressões ponderadas por propensão como DR. Não implementa explicitamente um estimador AIPW; não se atribui a essas tabelas garantia de dupla robustez.
- Oster compara modelos que podem reter diferentes observações após remover singletons. Esses limites são exploratórios.
- O bootstrap implementado opera sobre variáveis previamente residualizadas. A equivalência ao bootstrap com reabsorção dos efeitos fixos em cada réplica não foi demonstrada. Os p-valores WCR são os da implementação, sem certificação adicional.
- A rotina LSMR original não registra o motivo de parada; testes sintéticos não comprovam convergência de todas as regressões reais.
- O ajuste CR1 usado não desconta explicitamente os graus de liberdade dos efeitos fixos absorvidos.
- A origem/versão do parser não é filtrada na consulta SQL. A contagem depende da composição do snapshot; o contrato de contagem entre modos continua sem auditoria manual.
- O banco foi lido em modo somente leitura. Tamanho e mtime são controles de alteração, não teste de integridade SQLite.

## Resultados complementares

## Ampliação: fracasso

Ver [análise de fracasso](fracasso.md): taxas brutas, modelos ajustados, Holm para quatro testes e cobertura dos licitantes. Ampliação exploratória solicitada em 16/12/2026, após observar as estimativas.

### SRP

- [R_A_balanco_bruto.csv](resultados/R_A_balanco_bruto.csv)
- [R_A_descritivas.csv](resultados/R_A_descritivas.csv)
- [R_A_top_cnpj.csv](resultados/R_A_top_cnpj.csv)
- [R_A_uso.csv](resultados/R_A_uso.csv)
- [R_B_quantis.csv](resultados/R_B_quantis.csv)
- [R_B_testes_brutos.csv](resultados/R_B_testes_brutos.csv)
- [R_C_escada.csv](resultados/R_C_escada.csv)
- [R_D_cem.csv](resultados/R_D_cem.csv)
- [R_D_cem_balanco.csv](resultados/R_D_cem_balanco.csv)
- [R_E_ipw.csv](resultados/R_E_ipw.csv)
- [R_F_oster.csv](resultados/R_F_oster.csv)
- [R_G_iv.csv](resultados/R_G_iv.csv)
- [R_H_eventos.csv](resultados/R_H_eventos.csv)
- [R_H_eventos_coef.csv](resultados/R_H_eventos_coef.csv)
- [R_I_heterogeneidade.csv](resultados/R_I_heterogeneidade.csv)
- [R_J_sensibilidade.csv](resultados/R_J_sensibilidade.csv)
- [R_K_pdf.csv](resultados/R_K_pdf.csv)
- [R_L_licitantes.csv](resultados/R_L_licitantes.csv)

### Sigilo

- [S_A_balanco_bruto.csv](resultados/S_A_balanco_bruto.csv)
- [S_A_descritivas.csv](resultados/S_A_descritivas.csv)
- [S_A_top_cnpj.csv](resultados/S_A_top_cnpj.csv)
- [S_A_uso.csv](resultados/S_A_uso.csv)
- [S_B_quantis.csv](resultados/S_B_quantis.csv)
- [S_B_testes_brutos.csv](resultados/S_B_testes_brutos.csv)
- [S_C_escada.csv](resultados/S_C_escada.csv)
- [S_D_cem.csv](resultados/S_D_cem.csv)
- [S_D_cem_balanco.csv](resultados/S_D_cem_balanco.csv)
- [S_E_ipw.csv](resultados/S_E_ipw.csv)
- [S_F_oster.csv](resultados/S_F_oster.csv)
- [S_G_iv.csv](resultados/S_G_iv.csv)
- [S_H_eventos.csv](resultados/S_H_eventos.csv)
- [S_H_eventos_coef.csv](resultados/S_H_eventos_coef.csv)
- [S_I_heterogeneidade.csv](resultados/S_I_heterogeneidade.csv)
- [S_J_sensibilidade.csv](resultados/S_J_sensibilidade.csv)
- [S_K_pdf.csv](resultados/S_K_pdf.csv)
- [S_L_licitantes.csv](resultados/S_L_licitantes.csv)

### Licitantes

- [L_A_balanco_bruto.csv](resultados/L_A_balanco_bruto.csv)
- [L_A_descritivas.csv](resultados/L_A_descritivas.csv)
- [L_A_por_faixa.csv](resultados/L_A_por_faixa.csv)
- [L_A_top_cnpj.csv](resultados/L_A_top_cnpj.csv)
- [L_A_uso.csv](resultados/L_A_uso.csv)
- [L_B_quantis.csv](resultados/L_B_quantis.csv)
- [L_B_testes_brutos.csv](resultados/L_B_testes_brutos.csv)
- [L_C_escada.csv](resultados/L_C_escada.csv)
- [L_D_cem.csv](resultados/L_D_cem.csv)
- [L_D_cem_balanco.csv](resultados/L_D_cem_balanco.csv)
- [L_E_ipw.csv](resultados/L_E_ipw.csv)
- [L_F_oster.csv](resultados/L_F_oster.csv)
- [L_I_heterogeneidade.csv](resultados/L_I_heterogeneidade.csv)
- [L_J_sensibilidade.csv](resultados/L_J_sensibilidade.csv)
- [L_K_pdf.csv](resultados/L_K_pdf.csv)

Todos os blocos esperados possuem arquivos. As ressalvas metodológicas acima permanecem; conclusão operacional não equivale a validação causal ou certificação integral da inferência.
