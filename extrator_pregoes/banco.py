"""SQLite: tabelas `itens` (uma linha por item), `licitantes` (uma por licitante em cada item) e `lances` (uma por lance).

Cada execução atualiza o que foi processado (INSERT OR REPLACE) e mantém o resto. Ao regravar um item, os
licitantes antigos dele são apagados antes, para não sobrarem os de uma leitura anterior.
"""

import sqlite3
from datetime import datetime
from decimal import Decimal
from pathlib import Path

from .modelo import (CHAVE_ITEM, CHAVE_LANCE, CHAVE_LICITANTE, COLUNAS_ITEM, COLUNAS_LANCE, COLUNAS_LICITANTE,
                     LanceItem, Licitante, RegistroPregao)


def _tipo(modelo, campo):
    anotacao = str(modelo.model_fields[campo].annotation)
    if "Decimal" in anotacao:
        return "NUMERIC"
    if "int" in anotacao or "bool" in anotacao:
        return "INTEGER"
    return "TEXT"


def _valor(v):
    if isinstance(v, Decimal):
        return str(v)
    if isinstance(v, datetime):
        return v.isoformat(sep=" ")
    if isinstance(v, bool):
        return int(v)
    return v


def _preparar(con, tabela, modelo, colunas, chave):
    definicoes = ", ".join(f"{c} {_tipo(modelo, c)}" for c in colunas)
    info = list(con.execute(f"PRAGMA table_info({tabela})"))
    if not info:
        con.execute(f"CREATE TABLE {tabela} ({definicoes}, PRIMARY KEY ({', '.join(chave)}))")
        return
    existentes = {i[1] for i in info}
    for c in colunas:
        if c not in existentes:
            con.execute(f"ALTER TABLE {tabela} ADD COLUMN {c} {_tipo(modelo, c)}")


def gravar(registros, licitantes, lances, destino):
    """Grava itens com chave completa, seus licitantes e lances. Devolve (itens, sem_chave, licitantes, lances)."""
    destino = Path(destino)
    destino.parent.mkdir(parents=True, exist_ok=True)
    itens = [r.model_dump() for r in registros]
    com_chave = [i for i in itens if all(i.get(c) is not None for c in CHAVE_ITEM)]
    chaves = {tuple(i[c] for c in CHAVE_ITEM) for i in com_chave}
    lics = [l.model_dump() for l in licitantes if tuple(getattr(l, c) for c in CHAVE_ITEM) in chaves]
    lans = [l.model_dump() for l in lances if tuple(getattr(l, c) for c in CHAVE_ITEM) in chaves]

    with sqlite3.connect(destino) as con:
        _preparar(con, "itens", RegistroPregao, COLUNAS_ITEM, CHAVE_ITEM)
        _preparar(con, "licitantes", Licitante, COLUNAS_LICITANTE, CHAVE_LICITANTE)
        _preparar(con, "lances", LanceItem, COLUNAS_LANCE, CHAVE_LANCE)
        con.execute("CREATE INDEX IF NOT EXISTS licitantes_documento ON licitantes (chave_documento)")
        con.execute("CREATE INDEX IF NOT EXISTS lances_documento ON lances (chave_documento)")
        for tabela in ("licitantes", "lances"):
            con.executemany(
                f"DELETE FROM {tabela} WHERE " + " AND ".join(f"{c} = ?" for c in CHAVE_ITEM), sorted(chaves))
        con.executemany(
            f"INSERT OR REPLACE INTO itens ({', '.join(COLUNAS_ITEM)}) VALUES ({', '.join('?' * len(COLUNAS_ITEM))})",
            [[_valor(i[c]) for c in COLUNAS_ITEM] for i in com_chave])
        con.executemany(
            f"INSERT OR REPLACE INTO licitantes ({', '.join(COLUNAS_LICITANTE)}) "
            f"VALUES ({', '.join('?' * len(COLUNAS_LICITANTE))})",
            [[_valor(l[c]) for c in COLUNAS_LICITANTE] for l in lics])
        con.executemany(
            f"INSERT OR REPLACE INTO lances ({', '.join(COLUNAS_LANCE)}) VALUES ({', '.join('?' * len(COLUNAS_LANCE))})",
            [[_valor(l[c]) for c in COLUNAS_LANCE] for l in lans])
    return len(com_chave), len(itens) - len(com_chave), len(lics), len(lans)
