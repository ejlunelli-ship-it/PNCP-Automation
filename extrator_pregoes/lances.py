"""Lances de um item, um por linha da tabela "Lances do Item", com a etapa em que o parser os classificou."""

from contextlib import contextmanager

from extrator_homologacao import campos, tabelas
from extrator_homologacao import normalizacao as norm

from .licitantes import _documento_do_lance


@contextmanager
def capturar_etapas():
    """Guarda a classificação (lance, etapa) que `extrator_homologacao` calcula e descarta.

    `extracao.extrair_lances` chama `campos.resumir_lances(classificados, criterio)` com a lista completa; este
    contexto troca a função por uma que anota a lista e chama a original, sem mudar o resultado. Fora do
    contexto, o módulo volta ao normal. Itens que o parser não separa em etapas (sem marcos, sem lances)
    deixam a lista vazia e a etapa sai vazia.
    """
    original = campos.resumir_lances
    capturado = []

    def intermediaria(classificados, criterio):
        capturado[:] = classificados
        return original(classificados, criterio)

    campos.resumir_lances = intermediaria
    try:
        yield capturado
    finally:
        campos.resumir_lances = original


def _chave(l):
    return (l.data_hora, norm.digitos(l.participante), l.valor, l.excluido, l.pagina)


def montar_lances(bloco, dados, classificados, percentuais=None):
    """Lista de dicts (campos de `modelo.LanceItem`, sem a identificação do item).

    `classificados`: o que `capturar_etapas` guardou. `percentuais`: mapa valor → desconto (Maior Desconto).
    `lance_vencedor`: o último lance não excluído do vencedor com o valor do lance aceito.
    """
    lances = tabelas.ler_lances(bloco.lances)[0] if bloco.lances else []
    etapas = {}
    for l, etapa in classificados:  # lances idênticos (mesma chave) saem na ordem em que foram lidos
        etapas.setdefault(_chave(l), []).append(etapa)

    aceito_doc = dados.get("cnpj_fornecedor_lance_aceito")
    aceito_chave = campos.chave_fornecedor(aceito_doc) if aceito_doc else None
    aceito_valor = dados.get("lance_aceito")
    vencedor = None
    if aceito_chave and aceito_valor is not None:
        candidatos = [i for i, l in enumerate(lances)
                      if not l.excluido and campos.chave_fornecedor(_documento_do_lance(l.participante)) == aceito_chave
                      and l.valor == aceito_valor]
        vencedor = max(candidatos, key=lambda i: (lances[i].data_hora, i)) if candidatos else None

    saida = []
    for i, l in enumerate(lances):
        doc = _documento_do_lance(l.participante)
        fila = etapas.get(_chave(l))
        saida.append({
            "ordem": i + 1, "documento": doc, "chave_documento": campos.chave_fornecedor(doc),
            "data_hora": l.data_hora, "valor": l.valor,
            "percentual": (percentuais or {}).get(l.valor), "excluido": l.excluido,
            "etapa": (fila.pop(0) if fila else None),
            "lance_vencedor": (i == vencedor) if aceito_chave and aceito_valor is not None else None,
        })
    return saida
