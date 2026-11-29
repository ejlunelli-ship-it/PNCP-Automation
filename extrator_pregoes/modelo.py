"""Modelos: a linha do item (todos os campos do extrator_homologacao + resumo dos licitantes) e a linha de licitante."""

from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field

from extrator_homologacao.validacao import COLUNAS as COLUNAS_ANTIGAS
from extrator_homologacao.validacao import Dinheiro, Percentual, RegistroExtracao

TIPOS_DOCUMENTO = ("CNPJ", "CPF", "ESTRANGEIRO", "OUTRO")


class RegistroPregao(RegistroExtracao):
    """Uma linha = um PDF (um item). Os campos herdados são os do extrator_homologacao 1.10.0."""

    quantidade_licitantes: Annotated[int, Field(ge=0)] | None = None  # distintos, nas tabelas de propostas e de lances
    licitantes: str | None = None  # documentos de todos os licitantes, separados por "; "


class Licitante(BaseModel):
    """Uma linha = um licitante em um item. Chave: uasg + modalidade_compra + numero_compra + item + chave_documento."""

    model_config = ConfigDict(extra="forbid")

    uasg: str | None = None
    modalidade_compra: str | None = None
    numero_compra: str | None = None
    item: int | None = None
    grupo: str | None = None
    modo_disputa: str | None = None
    ordem: int | None = None                  # posição na tabela de propostas (lances sem proposta vêm depois)
    documento: str                            # como aparece no PDF (CNPJ/CPF formatado ou ESTRANG...)
    chave_documento: str                      # só os dígitos (ou o identificador), para junções
    tipo_documento: str                       # CNPJ, CPF, ESTRANGEIRO ou OUTRO
    nome: str | None = None
    valor_ofertado: Dinheiro | None = None    # valor da tabela de propostas (último ofertado, unitário)
    valor_proposta: Dinheiro | None = None    # "Valor proposta:" (proposta inicial)
    valor_negociado: Dinheiro | None = None   # "Valor negociado:"
    situacao_proposta: str | None = None
    desclassificado: bool | None = None       # desclassificado, recusado ou inabilitado na tabela de propostas
    vencedor: bool | None = None              # é o fornecedor do lance aceito
    quantidade_lances: int | None = None      # lances válidos (sem os excluídos)
    lances_excluidos: int | None = None
    melhor_lance: Dinheiro | None = None      # melhor lance válido deste licitante na tabela de lances
    na_tabela_propostas: bool
    na_tabela_lances: bool
    arquivo_origem: str | None = None
    hash_arquivo: str | None = None
    versao_parser: str | None = None


class LanceItem(BaseModel):
    """Uma linha = um lance da tabela "Lances do Item", na ordem do PDF. Chave: item + ordem.

    Fechado/Aberto: a etapa fechada não tem lances na tabela (são as propostas "Valor proposta", que ficam em
    `licitantes`); os lances daqui são da etapa aberta (ou do desempate).
    """

    model_config = ConfigDict(extra="forbid")

    uasg: str | None = None
    modalidade_compra: str | None = None
    numero_compra: str | None = None
    item: int | None = None
    grupo: str | None = None
    modo_disputa: str | None = None
    ordem: int                                # posição na tabela de lances do PDF
    documento: str
    chave_documento: str                      # liga à tabela licitantes
    data_hora: datetime | None = None
    valor: Dinheiro                           # unitário, em R$ (Maior Desconto: o valor em R$ do par "P% (R$ V)")
    percentual: Percentual | None = None      # Maior Desconto: desconto em %, quando o par é encontrado
    excluido: bool                            # lance marcado com * no PDF
    etapa: str | None = None                  # aberta, fechada ou desempate; vazio se o parser não separou as etapas
    lance_vencedor: bool | None = None        # lance de onde saiu o lance aceito (último do vencedor com o valor aceito)
    arquivo_origem: str | None = None
    hash_arquivo: str | None = None
    versao_parser: str | None = None


COLUNAS_ITEM = list(RegistroPregao.model_fields)
COLUNAS_LICITANTE = list(Licitante.model_fields)
COLUNAS_LANCE = list(LanceItem.model_fields)
CHAVE_ITEM = ("uasg", "modalidade_compra", "numero_compra", "item")
CHAVE_LICITANTE = CHAVE_ITEM + ("chave_documento",)
CHAVE_LANCE = CHAVE_ITEM + ("ordem",)
assert set(COLUNAS_ANTIGAS) <= set(COLUNAS_ITEM)  # nenhum campo do parser antigo pode faltar
