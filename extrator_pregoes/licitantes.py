"""Licitantes de um item: união dos fornecedores da tabela de propostas e da tabela de lances."""

from extrator_homologacao import campos, tabelas
from extrator_homologacao import normalizacao as norm


def tipo_documento(documento):
    """CNPJ (14 dígitos), CPF (11), ESTRANGEIRO (ESTRANG...) ou OUTRO."""
    if (documento or "").upper().startswith("ESTRANG"):
        return "ESTRANGEIRO"
    n = len(norm.digitos(documento))
    return "CNPJ" if n == 14 else "CPF" if n == 11 else "OUTRO"


def _documento_do_lance(participante):
    return norm.documento(participante) or (participante or "").strip()


def montar_licitantes(bloco, dados, antigo):
    """Lista de dicts (campos de `modelo.Licitante`, sem os de identificação do item).

    Entram todos os que aparecem em "Propostas do Item" ou em "Lances do Item", sem repetição (a chave é
    só os dígitos do documento). Quem deu lance e não tem proposta listada entra com
    `na_tabela_propostas = False`.
    """
    propostas = tabelas.ler_propostas(bloco.propostas, antigo) if bloco.propostas else []
    lances = tabelas.ler_lances(bloco.lances)[0] if bloco.lances else []
    fora = {campos.chave_fornecedor(d) for d in campos.fornecedores_desclassificados(propostas)}
    aceito = campos.chave_fornecedor(dados.get("cnpj_fornecedor_lance_aceito")) if dados.get("cnpj_fornecedor_lance_aceito") else None

    por_chave = {}
    for p in propostas:
        chave = campos.chave_fornecedor(p.documento)
        if chave in por_chave:  # a mesma empresa duas vezes na tabela: vale a primeira linha
            continue
        por_chave[chave] = {
            "ordem": len(por_chave) + 1, "documento": p.documento, "nome": p.nome or None,
            "valor_ofertado": p.valor_ofertado, "valor_proposta": p.valor_proposta,
            "valor_negociado": p.valor_negociado, "situacao_proposta": p.situacao or None,
            "na_tabela_propostas": True,
        }
    for l in lances:
        doc = _documento_do_lance(l.participante)
        chave = campos.chave_fornecedor(doc)
        if chave not in por_chave:
            por_chave[chave] = {"ordem": len(por_chave) + 1, "documento": doc, "nome": None, "valor_ofertado": None,
                                "valor_proposta": None, "valor_negociado": None, "situacao_proposta": None,
                                "na_tabela_propostas": False}

    saida = []
    for chave, l in por_chave.items():
        meus = [x for x in lances if campos.chave_fornecedor(_documento_do_lance(x.participante)) == chave]
        validos = [x.valor for x in meus if not x.excluido]
        l.update(
            chave_documento=chave, tipo_documento=tipo_documento(l["documento"]),
            desclassificado=chave in fora if propostas else None,
            vencedor=(chave == aceito) if aceito else None,
            quantidade_lances=len(validos), lances_excluidos=sum(1 for x in meus if x.excluido),
            melhor_lance=min(validos) if validos else None,  # em R$, o menor vale em Menor Preço e Maior Desconto
            na_tabela_lances=bool(meus),
        )
        saida.append(l)
    return saida
