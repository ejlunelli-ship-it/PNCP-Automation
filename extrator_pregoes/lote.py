"""Lote: hash SHA-256, cache por hash + versão do parser, processos em paralelo."""

import json
import logging
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
from datetime import datetime
from decimal import Decimal
from pathlib import Path

from pydantic import ValidationError

from extrator_homologacao import layouts
from extrator_homologacao.extracao import RelatorioNaoSuportado
from extrator_homologacao.lote import chave_cache, descobrir_pdfs, sha256  # noqa: F401 (descobrir_pdfs reexportado)
from extrator_homologacao.texto import extrair_paginas, paginas_em_ordem_visual
from extrator_homologacao.validacao import ERRO, OK, REVISAR, validar

from . import VERSAO_PARSER
from .extracao import extrair_documento
from .modelo import CHAVE_ITEM, LanceItem, Licitante, RegistroPregao

log = logging.getLogger(__name__)
HASH_THREADS = 8


def processar_pdf(caminho, ocr=True):
    """Devolve (RegistroPregao, [Licitante], [LanceItem]). Nunca lança exceção: erros viram status ERRO."""
    caminho = Path(caminho)
    base = {"arquivo_origem": str(caminho), "versao_parser": VERSAO_PARSER,
            "processado_em": datetime.now().replace(microsecond=0)}
    try:
        base["hash_arquivo"] = sha256(caminho)
        paginas, usou_ocr = extrair_paginas(caminho, ocr=ocr)
        base["usou_ocr"] = usou_ocr
        layout = layouts.ATUAL if usou_ocr else layouts.detectar(paginas)
        if layout == layouts.ANTIGO:
            paginas = paginas_em_ordem_visual(caminho)
        r, lics, lances = extrair_documento(paginas, caminho.name, layout)
        if usou_ocr:
            r.avisos.append("texto obtido por OCR: conferir valores")
        problemas = r.problemas + validar(r.dados)
        mensagens = problemas + [f"[aviso] {a}" for a in r.avisos]
        registro = RegistroPregao(
            **base, **r.dados,
            quantidade_licitantes=len(lics) if lics else (0 if r.dados.get("resultado") == "DESERTO" else None),
            licitantes="; ".join(l["documento"] for l in lics) or None,
            fontes_extracao="; ".join(r.fontes) or None,
            status_extracao=REVISAR if problemas else OK,
            erros_extracao=" | ".join(mensagens) or None,
        )
        ident = {c: r.dados.get(c) for c in CHAVE_ITEM} | {"grupo": r.dados.get("grupo"),
                                                           "modo_disputa": r.dados.get("modo_disputa")}
        tecnicos = {"arquivo_origem": str(caminho), "hash_arquivo": base["hash_arquivo"], "versao_parser": VERSAO_PARSER}
        return (registro, [Licitante(**ident, **l, **tecnicos) for l in lics],
                [LanceItem(**ident, **l, **tecnicos) for l in lances])
    except RelatorioNaoSuportado as e:
        log.warning("%s: %s", caminho, e)
        return RegistroPregao(**base, status_extracao=ERRO, erros_extracao=str(e)), [], []
    except ValidationError as e:
        log.exception("validação do modelo falhou em %s", caminho)
        return RegistroPregao(**base, status_extracao=ERRO, erros_extracao=f"modelo inválido: {e}"), [], []
    except Exception as e:  # um PDF com problema não interrompe o lote
        log.exception("erro ao processar %s", caminho)
        return RegistroPregao(**base, status_extracao=ERRO, erros_extracao=f"{type(e).__name__}: {e}"), [], []


def _json_padrao(v):
    if isinstance(v, Decimal):
        return str(v)
    if isinstance(v, datetime):
        return v.isoformat()
    raise TypeError(type(v))


def carregar_cache(caminho):
    """{chave: {registro, licitantes, lances}} somente da versão atual do parser."""
    caminho = Path(caminho)
    if not caminho.exists():
        return {}
    try:
        dados = json.loads(caminho.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        log.warning("cache ilegível em %s; ignorando", caminho)
        return {}
    return {h: v for h, v in dados.items() if v["registro"].get("versao_parser") == VERSAO_PARSER}


def salvar_cache(caminho, cache):
    caminho = Path(caminho)
    caminho.parent.mkdir(parents=True, exist_ok=True)
    tmp = caminho.with_suffix(".tmp")
    tmp.write_text(json.dumps(cache, ensure_ascii=False, indent=1, default=_json_padrao), encoding="utf-8")
    tmp.replace(caminho)


def processar_lote(pdfs, cache_path=None, reprocessar=False, ocr=True, workers=1):
    """Devolve (registros, licitantes, lances): um registro por PDF, na ordem recebida, e as listas de todos."""
    cache = {} if (reprocessar or not cache_path) else carregar_cache(cache_path)
    resultados = [None] * len(pdfs)
    pendentes = {}

    def _hash(pdf):
        try:
            return sha256(pdf), None
        except OSError as e:
            return None, e

    with ThreadPoolExecutor(max_workers=HASH_THREADS) as ex:
        hashes = list(ex.map(_hash, pdfs, chunksize=64))
    for i, (pdf, (h_arq, erro)) in enumerate(zip(pdfs, hashes)):
        if erro is not None:
            resultados[i] = (RegistroPregao(arquivo_origem=str(pdf), versao_parser=VERSAO_PARSER,
                                            status_extracao=ERRO, erros_extracao=f"leitura: {erro}"), [], [])
            continue
        h = chave_cache(h_arq, pdf)
        if h in cache:
            v = cache[h]
            resultados[i] = (RegistroPregao(**{**v["registro"], "arquivo_origem": str(pdf)}),
                             [Licitante(**{**l, "arquivo_origem": str(pdf)}) for l in v["licitantes"]],
                             [LanceItem(**{**l, "arquivo_origem": str(pdf)}) for l in v["lances"]])
            continue
        pendentes.setdefault(h, []).append(i)

    log.info("%d PDF(s): %d do cache, %d a processar (%d distintos)", len(pdfs),
             sum(r is not None for r in resultados), sum(map(len, pendentes.values())), len(pendentes))
    unicos = [(h, pdfs[idx[0]]) for h, idx in pendentes.items()]
    if workers > 1 and len(unicos) > 1:
        with ProcessPoolExecutor(max_workers=workers) as ex:
            feitos = list(ex.map(processar_pdf, [p for _, p in unicos], [ocr] * len(unicos), chunksize=4))
    else:
        feitos = [processar_pdf(p, ocr) for _, p in unicos]

    for (h, _), (reg, lics, lances) in zip(unicos, feitos):
        log.info("%s: %s%s", reg.arquivo_origem, reg.status_extracao,
                 f" - {reg.erros_extracao}" if reg.status_extracao != OK and reg.erros_extracao else "")
        if reg.status_extracao != ERRO:
            cache[h] = {"registro": reg.model_dump(), "licitantes": [l.model_dump() for l in lics],
                        "lances": [l.model_dump() for l in lances]}
        for i in pendentes[h]:
            resultados[i] = (reg.model_copy(update={"arquivo_origem": str(pdfs[i])}),
                             [l.model_copy(update={"arquivo_origem": str(pdfs[i])}) for l in lics],
                             [l.model_copy(update={"arquivo_origem": str(pdfs[i])}) for l in lances])
    if cache_path:
        salvar_cache(cache_path, cache)
    return ([r for r, _, _ in resultados], [l for _, ls, _ in resultados for l in ls],
            [l for _, _, ls in resultados for l in ls])
