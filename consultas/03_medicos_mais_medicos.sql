-- ============================================================
-- MÉDICOS DO PROGRAMA MAIS MÉDICOS POR MUNICÍPIO
--
-- Banco: Base dos Dados (Google BigQuery)
-- Período: 2013 a 2018 (dezembro de cada ano)
-- Saída: uma linha por município e ano
--
-- Conta os profissionais registrados no CNES com tipo de
-- conselho '83', usado para identificar os médicos do programa
-- que atuavam sem CRM.
-- ============================================================

-- Quantidade de Médicos do Mais médicos
SELECT
    id_municipio,
    ano,
    count(id_registro_conselho) AS qt_med_pmm

FROM `basedosdados.br_ms_cnes.profissional`

WHERE (ano BETWEEN 2013 AND 2018)
  AND (mes = 12)
  AND (tipo_conselho = '83') -- Médicos do Mais médicos

GROUP BY id_municipio, ano
