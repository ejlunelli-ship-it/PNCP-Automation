"""Excel: abas `relatorios` (um PDF por linha), `revisar`, `licitantes`, `lances` e `metadados`."""

from datetime import datetime
from pathlib import Path

import pandas as pd
from openpyxl.cell.cell import ILLEGAL_CHARACTERS_RE
from openpyxl.utils import get_column_letter

from extrator_homologacao.validacao import OK

from . import VERSAO_PARSER
from .modelo import COLUNAS_ITEM, COLUNAS_LANCE, COLUNAS_LICITANTE

PERCENTUAIS = {c for c in COLUNAS_ITEM if c.endswith("_percentual")} | {"percentual"}
MONETARIAS = ({c for c in COLUNAS_ITEM if c.startswith(("valor_", "melhor_lance")) or c == "lance_aceito"}
              | {"valor_ofertado", "valor_proposta", "valor_negociado", "melhor_lance", "valor"}) - PERCENTUAIS
TEXTO = {"documento", "chave_documento"}  # CNPJ/CPF como texto, sem virar número
LARGURA_MAX = 60


def _dataframe(linhas, colunas):
    df = pd.DataFrame(linhas, columns=colunas)
    df = df.astype(object).where(df.notna(), None)
    return df.map(lambda v: ILLEGAL_CHARACTERS_RE.sub("", v) if isinstance(v, str) else v)


def _formatar(ws, df):
    ws.freeze_panes = "A2"
    ws.auto_filter.ref = ws.dimensions
    for i, coluna in enumerate(df.columns, start=1):
        letra = get_column_letter(i)
        amostra = [len(str(coluna))] + [len(str(v)) for v in df[coluna].head(200) if v is not None]
        ws.column_dimensions[letra].width = min(max(amostra) + 2, LARGURA_MAX)
        formato = ('#,##0.0000' if coluna in MONETARIAS else '0.00' if coluna in PERCENTUAIS
                   else '@' if coluna in TEXTO else None)
        if formato:
            for celula in ws[letra][1:]:
                celula.number_format = formato


def gerar_excel(registros, licitantes, lances, destino):
    destino = Path(destino)
    destino.parent.mkdir(parents=True, exist_ok=True)
    itens = _dataframe([r.model_dump() for r in registros], COLUNAS_ITEM)
    lics = _dataframe([l.model_dump() for l in licitantes], COLUNAS_LICITANTE)
    lans = _dataframe([l.model_dump() for l in lances], COLUNAS_LANCE)
    revisar = itens[itens["status_extracao"] != OK]
    meta = pd.DataFrame([
        ("versao_parser", VERSAO_PARSER),
        ("gerado_em", datetime.now().replace(microsecond=0).isoformat()),
        ("total_pdfs", len(itens)),
        ("total_licitantes", len(lics)),
        ("total_lances", len(lans)),
        *[(f"status_{s}", int(n)) for s, n in itens["status_extracao"].value_counts().items()],
        *[(f"modo_{m}", int(n)) for m, n in itens["modo_disputa"].fillna("(vazio)").value_counts().items()],
        ("observacao", "valores monetários unitários em R$; vazio = não informado/não identificado (nunca zero); "
                       "licitantes: todos os documentos das tabelas de propostas e de lances de cada item"),
    ], columns=["chave", "valor"])
    with pd.ExcelWriter(destino, engine="openpyxl") as w:
        for nome, tabela in (("relatorios", itens), ("revisar", revisar), ("licitantes", lics), ("lances", lans)):
            tabela.to_excel(w, sheet_name=nome, index=False)
            _formatar(w.sheets[nome], tabela)
        meta.to_excel(w, sheet_name="metadados", index=False)
    return destino
