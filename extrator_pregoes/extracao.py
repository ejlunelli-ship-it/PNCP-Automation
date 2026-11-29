"""Um relatório → campos do item (extrator_homologacao) + licitantes."""

from extrator_homologacao import campos, layouts
from extrator_homologacao import normalizacao as norm
from extrator_homologacao.extracao import (TIPOS_SUPORTADOS, RelatorioNaoSuportado, Resultado, escolher_item,
                                           extrair_item)
from extrator_homologacao.secoes import segmentar
from extrator_homologacao.texto import linhas_limpas

from .lances import capturar_etapas, montar_lances
from .licitantes import montar_licitantes

MODOS = ("aberto", "aberto/fechado", "fechado/aberto")


def extrair_documento(paginas, nome_arquivo, layout=layouts.ATUAL):
    """Devolve (Resultado, licitantes, lances). Mesma leitura do extrator_homologacao; os licitantes vêm das tabelas
    "Propostas do Item" e "Lances do Item" do mesmo bloco."""
    linhas = linhas_limpas(paginas)
    antigo = layout == layouts.ANTIGO
    if antigo:
        linhas = layouts.normalizar(linhas)
    documento = segmentar(linhas, antigo=antigo)
    documento.layout = layout
    if documento.tipo not in TIPOS_SUPORTADOS:
        raise RelatorioNaoSuportado(f"tipo de relatório não suportado: {documento.tipo or 'não identificado'}")

    r = Resultado()
    r.dados["tipo_relatorio"] = documento.tipo
    r.dados.update(campos.campos_cabecalho(documento.cabecalho))
    if antigo:
        r.fontes.append("layout antigo: texto na ordem visual da página")
    r.fontes.append(f"uasg/pregao/modo_disputa: cabeçalho {documento.cabecalho.paginas}")

    bloco, problema = escolher_item(documento, nome_arquivo)
    if bloco is None:
        r.problemas.append(problema)
        return r, [], []
    with capturar_etapas() as classificados:
        extrair_item(bloco, r, documento)
    modo = (r.dados.get("modo_disputa") or "").strip().lower()
    if modo and modo not in MODOS:
        r.avisos.append(f"modo de disputa {r.dados['modo_disputa']!r} fora dos três suportados")

    licitantes = montar_licitantes(bloco, r.dados, antigo)
    lances = montar_lances(bloco, r.dados, classificados, _percentuais(bloco, r.dados))
    r.fontes.append(f"licitantes: Propostas do Item {bloco.numero} {getattr(bloco.propostas, 'paginas', None)}; "
                    f"Lances do Item {bloco.numero} {getattr(bloco.lances, 'paginas', None)}")
    return r, licitantes, lances


def _percentuais(bloco, dados):
    """Maior Desconto: {valor em R$: percentual} dos pares "P% (R$ V)" do item (a mesma leitura dos *_percentual)."""
    if "maior desconto" not in (dados.get("criterio_julgamento_item") or "").lower():
        return None
    secoes = (bloco.cabecalho, bloco.propostas, bloco.lances, bloco.chat, bloco.eventos)
    textos = [norm.juntar_quebras(" ".join(s.textos)) for s in secoes if s]
    return campos.percentuais_do_item(textos, dados.get("valor_estimado"))[0]
