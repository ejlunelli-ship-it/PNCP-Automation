# Protocolo: sensibilidade da construção do índice de preços (24/11/2026)

**Status:** análise exploratória de robustez de mensuração, definida após conhecer o resultado principal de −1,91 log-pontos. Nenhuma referência será escolhida pelo valor-p. Este arquivo é registrado antes de executar as novas variantes.

## Auditoria do desenho original

Fontes: `testes_desenho_causal_20261123/{preparar,comum,motor,executar}.py`, `robustez_dispersao_20261123/motor_robustez.py`, `testes_desenho_causal_20261123/exploratorio_referencia.py`. Os caches efetivos estão em `dados/testes_desenho_causal/`; o banco nacional está em `../dados/pncp.db` e não será modificado.

* A1: média de `logp` dos itens homologados de material, de menor preço, com CATMAT e unidade normalizada iguais no trimestre de abertura, excluindo **toda** a UASG focal. Mínimos: cinco itens e três outras UASGs. O item é mantido se `|logp−ref| ≤ ln(10)`.
* Normalização: `SINONIMOS` e `norm_un` de `preparar.py`; apenas grafias são unificadas. Produto = CATMAT × unidade normalizada; `tri = m // 3`.
* A compra recebe a média não ponderada dos índices dos itens elegíveis. A média por UASG × meia janela pondera igualmente as compras; o DiD do evento subtrai a média simples dos controles limpos da mesma esfera. Janelas [m−6,m) e [m,m+6), ao menos duas compras tratadas por lado, cinco controles, sem evento de controle a menos de seis meses.
* Estimando principal: média de `sinal × DiD` dos eventos, com `sinal=+1` para A→AF e `−1` para AF→A. Peso de precisão `1/(a+b h)`, `h=1/c_pre+1/c_pos`; `a,b` vêm de `poder.json` e são mantidos fixos. Inferência: cluster CNPJ, WCR Webb com 9.999 repetições, IC95 invertido.
* G exploratória anterior = B2: média geométrica **entre UASGs** das médias aritméticas **dentro das UASGs**. A G anterior usava mínimo de três itens; aqui as 14 variantes usarão cinco itens e três outras UASGs.

## Escopo temporal confirmado pelo usuário

O usuário inicialmente escolheu o corte em 31/10/2025. Antes de aceitar qualquer estimativa dessa execução, corrigiu a instrução: **“não utilize outubro como limite. o limite são os dados da base.”** Este protocolo foi atualizado antes das estimativas que valerão para o relatório. As saídas provisórias da execução com corte em outubro foram descartadas como resultado analítico e serão sobrescritas.

O estudo reproduz a amostra principal do projeto, com Pregão Eletrônico A/AF da fonte `dados_abertos`: itens de material com abertura de janeiro de 2022 a março de 2026, e compras que definem regimes até setembro de 2026. A restrição de itens em março de 2026 vem da queda de cobertura CATMAT a partir de abril, documentada no protocolo original; não é o antigo corte de validação. Serão usados os caches efetivamente gerados a partir de `pncp.db`, conferindo assinatura do banco e fórmulas. Os eventos utilizáveis do desenho original acabam em outubro de 2025 porque sua janela pós completa termina em março de 2026. Eventos posteriores a outubro de 2025 aparecem nos dados da base e serão descritos como extensão, mas não substituirão silenciosamente o estimando original de 152 eventos.

O resultado −1,91 lp e seus 152 eventos voltam a ser a primeira reprodução obrigatória. Os dados de novembro de 2025 a março de 2026 já foram examinados no estudo original, em 29 janelas de evento; portanto **não constituem validação independente intocada**. Não se selecionará especificação com base neles.

## Variantes fixadas

Em cada célula CATMAT × unidade normalizada × trimestre, remover antes todos os itens da UASG focal. Exigir preços positivos, cinco itens e três outras UASGs. A1: geométrica dos itens; A2: aritmética dos itens; A3: mediana dos itens; A4: aritmética após aparar `floor(0,1n)` itens em cada cauda; A5: geométrica após a mesma apara em log-preços. Nenhuma apara ocorre para n<10; não se interpolam quantis.

B1–B9: dentro da UASG comparadora, respectivamente, aritmética, geométrica ou mediana dos preços; entre UASGs, respectivamente, aritmética, geométrica ou mediana, na ordem da matriz solicitada. B2 = G; B5 é a geométrica das geométricas. A unidade focal jamais participa da ordenação ou do cálculo de cortes.

## Comparações e inferência

1. Recalcular A1 sob o corte temporal autorizado e conferir numericamente o leave-one-UASG-out e o índice. Reter a regra original de extremos `|Y_A1|≤ln(10)` como máscara única da comparação principal. Índices extremos nas demais variantes serão contados, não excluídos.
2. Calcular as 14 referências, a interseção global e as 13 interseções pareadas com A1. Manter eventos, controles, janelas, pesos e agregação por compra; comparar `β_k−β_A1` com influência pareada por CNPJ e bootstrap selvagem conjunto. Ajustar por Holm os 13 valores-p pareados.
3. Separar efeito da referência (amostra comum), seleção (amostra própria, mantendo pesos e desenho) e ponderação (precisão, igual por evento, igual por compra). Quando pesos ou eventos mudarem, declarar o estimando alterado.
4. Descrever distribuições dos índices, cobertura e diagnósticos de produto, UASG, dispersão e medicamentos. Sensibilidades secundárias: mês e semestre, dispersão contemporânea ≤0,80, dispersão histórica ≤0,80 e apresentação padronizada conforme código anterior, além de desconto `100(1−P/E)` separado.
5. HonestDiD para A1, A2, A3, B2, B5 somente após a comparação principal e somente com matriz de covariância própria de cada desfecho; restrição RM M̄=1. Um único trimestre pré limita o diagnóstico. Se não for computacionalmente viável, registrar a etapa pendente sem apresentar intervalos fictícios.

Semente fixa: 20261123, igual à inferência original para reproduzir o IC WCR. Nenhum ajuste posterior baseado em significância. Nenhum período será denominado validação independente intocada.
