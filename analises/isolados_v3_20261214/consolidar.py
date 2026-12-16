"""Consolida resultados existentes; não reestima nem altera o banco.

Uso: python consolidar.py. Recusa declarar conclusão com blocos ausentes.
"""
import hashlib
import json
from pathlib import Path
from datetime import datetime
import sys
import numpy as np
import pandas as pd

BASE = Path(__file__).resolve().parent
RES = BASE / 'resultados'
NOMES = {'R': 'SRP', 'S': 'Sigilo', 'L': 'Licitantes'}


def tabela(df):
    def valor(x):
        if pd.isna(x):
            return '—'
        if isinstance(x, (float, np.floating)):
            return f'{x:.4g}'
        return str(x).replace('|', '/')
    return '\n'.join(['| ' + ' | '.join(df.columns) + ' |',
                      '| ' + ' | '.join(['---'] * len(df.columns)) + ' |'] +
                     ['| ' + ' | '.join(map(valor, row)) + ' |' for row in df.itertuples(index=False, name=None)])


def main():
    esperados = []
    for t in NOMES:
        blocos = ['A_descritivas', 'B_testes_brutos', 'B_quantis', 'C_escada', 'D_cem', 'E_ipw',
                  'F_oster', 'I_heterogeneidade', 'J_sensibilidade', 'K_pdf']
        if t != 'L':
            blocos += ['G_iv', 'H_eventos', 'H_eventos_coef', 'L_licitantes']
        esperados += [f'{t}_{b}.csv' for b in blocos]
    faltantes = [n for n in esperados if not (RES / n).exists()]
    principais = []
    for t, nome in NOMES.items():
        d = pd.read_csv(RES / f'{t}_C_escada.csv')
        q = d[d.modelo.isin(['M3', 'M4']) & d.y.isin(['D1', 'D2'] + ([] if t == 'L' else ['homol']))].copy()
        assert len(q) == (4 if t == 'L' else 6)
        assert q[['beta', 'ep', 'p_holm_cr1', 'p_holm_wcr']].notna().all().all()
        assert ((q.p_holm_cr1 >= 0) & (q.p_holm_cr1 <= 1)).all()
        q.insert(0, 'fator', nome)
        q['criterio_numerico_protocolo'] = (q.p_holm_cr1 < .05) & (q.p_holm_wcr < .05) & (q.clusters_efetivos >= 20)
        principais.append(q)
    p = pd.concat(principais, ignore_index=True)
    p.to_csv(RES / 'principais_consolidados.csv', index=False)
    status = 'incompleto' if faltantes else 'execucao_consolidada_com_ressalvas'
    registro = {'data_consolidacao': datetime.now().isoformat(), 'status': status, 'faltantes': faltantes,
                'semente': 20261214, 'python': sys.version,
                'nota': 'Registro reconstruído ao concluir; não constitui registro contemporâneo ao início.'}
    meta = Path('D:/isolados_v3_trabalho/extracao_meta.json')
    if meta.exists():
        registro['extracao'] = json.loads(meta.read_text(encoding='utf-8'))
    banco = Path('D:/pncp_v3.db')
    if banco.exists():
        s = banco.stat()
        registro['banco_na_consolidacao'] = {'tamanho': s.st_size, 'mtime_ns': s.st_mtime_ns}
    registro['hashes'] = {str(f.relative_to(BASE)): hashlib.sha256(f.read_bytes()).hexdigest()
                         for f in [BASE / 'protocolo.md', *BASE.glob('*.py'), *RES.glob('*.csv')]}
    (BASE / 'registro_execucao.json').write_text(json.dumps(registro, ensure_ascii=False, indent=2), encoding='utf-8')
    texto = ['# Efeitos isolados: SRP, sigilo e licitantes', '', f'Status: **{status}**. Consolidação: {registro["data_consolidacao"]}.', '',
             '## Resultado principal', '',
             'SRP e sigilo não apresentam diferença estatisticamente significativa no preço relativo D2 nos modelos M3 e M4. '
             'A ausência de significância não demonstra equivalência. Mais licitantes se associam a preços relativos menores. '
             'Os resultados são associações condicionais, sem identificação causal.', '',
             'M3 controla produto × ano, UF × mês e UASG; M4 compara dentro de UASG × produto, com efeitos de mês. '
             'D1 é 100 ln(estimado/preço), D2 é 100 ln(preço/benchmark de outros CNPJs). '
             'O coeficiente de licitantes refere-se a uma unidade de ln(licitantes), não a um participante adicional. '
             'Homologação está em proporção nas tabelas; multiplicar coeficiente e intervalo por 100 para pontos percentuais.', '',
             tabela(p[['fator', 'y', 'modelo', 'obs', 'beta', 'ep', 'ic_inf', 'ic_sup', 'p_holm_cr1', 'p_holm_wcr', 'clusters_efetivos']]), '',
             '## Interpretação', '',
             'Para SRP, D2 é −0,75 pontos log em M3 e +0,06 em M4. A associação com homologação é −2,12 p.p. em M3, '
             'mas −1,13 p.p., sem significância, em M4. O placebo V1 positivo indica diferenças no orçamento estimado; '
             'desconto sobre o estimado não deve ser interpretado diretamente como economia causada pelo SRP.', '',
             'Para sigilo, D2 é −0,07 em M3 e +0,48 em M4. M4 depende de cerca de 12 clusters efetivos no preço '
             'e 17 no processo, abaixo do mínimo 20 definido pelo protocolo. O desconto maior em M3 não se traduz em preço relativo menor.', '',
             'Para licitantes, D2 é −11,92 em M3 e −13,13 em M4: dobrar a contagem corresponde a associações de aproximadamente '
             '−7,9% e −8,7% no preço relativo, respectivamente. Isso não demonstra o efeito de uma intervenção que atraia participantes. '
             'V1 positivo, seleção dos itens com PDF e endogeneidade da participação impedem essa interpretação.', '',
             '## Amostra', '', tabela(pd.read_csv(RES / 'funil.csv')), '',
             'A primeira linha de cada material/serviço no funil repete o universo extraído; não somar essas linhas. '
             'As amostras variam entre desfechos e modelos, inclusive pela retirada de singletons.', '',
             '## Limitações verificadas na consolidação', '',
             '- O protocolo contém duas descrições conflitantes dos controles: os modelos principais de SRP/sigilo não controlam licitantes. '
             'O bloco L apresenta a comparação com e sem esse mediador na mesma amostra.',
             '- O código rotula regressões ponderadas por propensão como DR. Não implementa explicitamente um estimador AIPW; '
             'não se atribui a essas tabelas garantia de dupla robustez.',
             '- Oster compara modelos que podem reter diferentes observações após remover singletons. Esses limites são exploratórios.',
             '- O bootstrap implementado opera sobre variáveis previamente residualizadas. A equivalência ao bootstrap com reabsorção '
             'dos efeitos fixos em cada réplica não foi demonstrada. Os p-valores WCR são os da implementação, sem certificação adicional.',
             '- A rotina LSMR original não registra o motivo de parada; testes sintéticos não comprovam convergência de todas as regressões reais.',
             '- O ajuste CR1 usado não desconta explicitamente os graus de liberdade dos efeitos fixos absorvidos.',
             '- A origem/versão do parser não é filtrada na consulta SQL. A contagem depende da composição do snapshot; '
             'o contrato de contagem entre modos continua sem auditoria manual.',
             '- O banco foi lido em modo somente leitura. Tamanho e mtime são controles de alteração, não teste de integridade SQLite.', '',
             '## Resultados complementares', '']
    texto += ['## Ampliação: fracasso', '',
              'Ver [análise de fracasso](fracasso.md): taxas brutas, modelos ajustados, Holm para quatro testes '
              'e cobertura dos licitantes. Ampliação exploratória solicitada em 16/12/2026, após observar as estimativas.', '']
    for t, nome in NOMES.items():
        texto += [f'### {nome}', '']
        for arquivo in sorted(RES.glob(f'{t}_*.csv')):
            if 'parcial' in arquivo.name:
                continue
            texto += [f'- [{arquivo.name}](resultados/{arquivo.name})']
        texto += ['']
    if faltantes:
        texto += ['## Etapas pendentes', '', *[f'- `{n}`' for n in faltantes], '',
                  'Este documento é provisório. Não há declaração de conclusão da execução.']
    else:
        texto += ['Todos os blocos esperados possuem arquivos. As ressalvas metodológicas acima permanecem; '
                  'conclusão operacional não equivale a validação causal ou certificação integral da inferência.']
    (BASE / 'relatorio.md').write_text('\n'.join(texto) + '\n', encoding='utf-8')
    if not faltantes:
        (BASE / 'conclusao.md').write_text('\n'.join(texto[:6]) + '\n\nMais licitantes se associam a preços menores; '
            'SRP e sigilo não apresentam diferença significativa no preço relativo nos modelos principais. '
            'Não há identificação causal. Consulte as limitações e tabelas no [relatório](relatorio.md).\n', encoding='utf-8')
    print(json.dumps({'status': status, 'faltantes': faltantes}, ensure_ascii=False))
    return 2 if faltantes else 0


if __name__ == '__main__':
    raise SystemExit(main())
