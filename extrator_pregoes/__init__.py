"""Extrator dos relatórios de pregão dos três modos de disputa (Aberto, Aberto/Fechado e Fechado/Aberto).

Reaproveita a leitura de `extrator_homologacao` (mesmos campos e regras por modo) e acrescenta o registro de
todos os licitantes de cada item (CNPJ, CPF ou identificador estrangeiro).
"""

VERSAO_PARSER = "2.0.0"
