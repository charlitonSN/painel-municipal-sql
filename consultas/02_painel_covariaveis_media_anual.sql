-- ============================================================
-- PAINEL DE COVARIÁVEIS MUNICIPAIS - MÉDIA ANUAL
--
-- Banco: Base dos Dados (Google BigQuery)
-- Período: 2008 a 2018
-- Saída: uma linha por município e ano
--
-- Versão final do painel. Em vez de usar um único mês, as
-- tabelas mensais (atenção básica, CNES e Bolsa Família) são
-- resumidas pela média dos meses do ano, o que suaviza a
-- variação de um mês para o outro.
-- ============================================================

WITH

-- ============================================================
-- PIB MUNICIPAL
-- ============================================================
pib_total AS (

    SELECT
        id_municipio,
        ano,
        pib

    FROM `basedosdados.br_ibge_pib.municipio`

    WHERE ano BETWEEN 2008 AND 2018
      AND id_municipio IS NOT NULL
),

-- ============================================================
-- POPULAÇÃO MUNICIPAL
-- ============================================================
populacao AS (

    SELECT
        id_municipio,
        ano,
        populacao

    FROM `basedosdados.br_ibge_populacao.municipio`

    WHERE ano BETWEEN 2008 AND 2018
      AND id_municipio IS NOT NULL
),

-- ============================================================
-- QUANTIDADE DE ESCOLAS PÚBLICAS
-- ============================================================
escolas AS (

    SELECT
        id_municipio,
        ano,
        COUNT(DISTINCT id_escola) AS qt_escolas

    FROM `basedosdados.br_inep_censo_escolar.escola`

    WHERE ano BETWEEN 2008 AND 2018
      AND rede <> '4'
      AND id_municipio IS NOT NULL

    GROUP BY
        id_municipio,
        ano
),

-- ============================================================
-- DISTORÇÃO IDADE-SÉRIE
-- ============================================================
idade_serie AS (

    SELECT
        id_municipio,
        ano,
        tdi_ef

    FROM `basedosdados.br_inep_indicadores_educacionais.municipio`

    WHERE localizacao = 'total'
      AND rede = 'publica'
      AND ano BETWEEN 2008 AND 2018
      AND id_municipio IS NOT NULL
),

-- ============================================================
-- SANEAMENTO
-- ============================================================
saneamento AS (

    SELECT
        id_municipio,
        ano,
        populacao_atendida_agua AS pop_agua,
        populacao_urbana AS pop_urb

    FROM `basedosdados.br_mdr_snis.municipio_agua_esgoto`

    WHERE ano BETWEEN 2008 AND 2018
      AND id_municipio IS NOT NULL
),

-- ============================================================
-- COBERTURA DA ATENÇÃO BÁSICA
-- ============================================================
cobertura_medica AS (

    SELECT
        id_municipio,
        ano,

        ROUND(AVG(carga_horaria_medica_atencao_basica_tradicional), 2)
            AS carga_horaria_med_ab,

        ROUND(AVG(quantidade_equipes_atencao_basica_total), 2)
            AS qt_equipe_ab,

        ROUND(AVG(quantidade_equipes_saude_familia), 2)
            AS qt_equipe_sf,

        ROUND(AVG(proporcao_cobertura_estrategia_saude_familia), 4)
            AS prop_cobert_esf,

        ROUND(AVG(proporcao_cobertura_total_atencao_basica), 4)
            AS prop_cobert_ab,

        ROUND(AVG(carga_horaria_enfermagem_atencao_basica_tradicional), 2)
            AS c_horaria_enf_ab

    FROM `basedosdados.br_ms_atencao_basica.municipio`

    WHERE ano BETWEEN 2008 AND 2018
      AND id_municipio IS NOT NULL

    GROUP BY
        id_municipio,
        ano

    ORDER BY
        id_municipio,
        ano
),

-- ============================================================
-- ESTABELECIMENTOS DA ATENÇÃO BÁSICA
-- ============================================================
estabelecimentos AS (

    WITH estabelecimentos_mensal AS (

        SELECT
            id_municipio,
            ano,
            mes,
            COUNT(DISTINCT id_estabelecimento_cnes) AS qt_estab_mes

        FROM `basedosdados.br_ms_cnes.estabelecimento`

        WHERE tipo_unidade IN ('1','2','15','71')
          AND ano BETWEEN 2008 AND 2018
          AND id_municipio IS NOT NULL

        GROUP BY
            id_municipio,
            ano,
            mes
    )

    SELECT
        id_municipio,
        ano,
        ROUND(AVG(qt_estab_mes), 2) AS qt_estab_ab_media

    FROM estabelecimentos_mensal

    GROUP BY
        id_municipio,
        ano

    ORDER BY
        id_municipio,
        ano
),

-- ============================================================
-- MÉDICOS SUS
-- ============================================================
medicos AS (

    WITH medicos_mensal AS (

        SELECT
            id_municipio,
            ano,
            mes,

            COUNT(DISTINCT id_registro_conselho) AS qt_medicos_mes,

            SUM(carga_horaria_ambulatorial) AS carga_ambul_mes

        FROM `basedosdados.br_ms_cnes.profissional`

        WHERE indicador_atende_sus = 1
          AND tipo_conselho = '71'
          AND ano BETWEEN 2008 AND 2018
          AND id_municipio IS NOT NULL

        GROUP BY
            id_municipio,
            ano,
            mes
    )

    SELECT
        id_municipio,
        ano,

        ROUND(AVG(qt_medicos_mes), 2) AS qt_medicos,

        ROUND(AVG(carga_ambul_mes), 2) AS carga_ambul

    FROM medicos_mensal

    GROUP BY
        id_municipio,
        ano

    ORDER BY
        id_municipio,
        ano
),

-- ============================================================
-- BOLSA FAMÍLIA
-- ============================================================
bolsa_familia AS (

    SELECT
        id_municipio,
        ano,

        ROUND(AVG(familias_beneficiarias_pbf), 2) AS familia_bf,
        ROUND(AVG(valor_pago_pbf), 2) AS valor_bf

    FROM `basedosdados.br_mc_indicadores.transferencias_municipio`

    WHERE ano BETWEEN 2008 AND 2018
      AND id_municipio IS NOT NULL

    GROUP BY
        id_municipio,
        ano

    ORDER BY
        id_municipio,
        ano
),

-- ============================================================
-- CHAVE DO PAINEL
-- ============================================================
chave AS (

    SELECT id_municipio, ano FROM pib_total

    UNION DISTINCT
    SELECT id_municipio, ano FROM populacao

    UNION DISTINCT
    SELECT id_municipio, ano FROM escolas

    UNION DISTINCT
    SELECT id_municipio, ano FROM idade_serie

    UNION DISTINCT
    SELECT id_municipio, ano FROM saneamento

    UNION DISTINCT
    SELECT id_municipio, ano FROM cobertura_medica

    UNION DISTINCT
    SELECT id_municipio, ano FROM estabelecimentos

    UNION DISTINCT
    SELECT id_municipio, ano FROM medicos

    UNION DISTINCT
    SELECT id_municipio, ano FROM bolsa_familia
)

-- ============================================================
-- PAINEL FINAL
-- ============================================================

SELECT

    c.id_municipio,
    c.ano,

    -- Desenvolvimento econômico
    pib_total.pib,

    -- Demografia
    populacao.populacao,

    -- Educação
    escolas.qt_escolas,
    idade_serie.tdi_ef,

    -- Saneamento
    saneamento.pop_agua,
    saneamento.pop_urb,

    -- Atenção Básica
    cobertura_medica.carga_horaria_med_ab,
    cobertura_medica.qt_equipe_ab,
    cobertura_medica.qt_equipe_sf,
    cobertura_medica.prop_cobert_esf,
    cobertura_medica.prop_cobert_ab,
    cobertura_medica.c_horaria_enf_ab,

    -- Estrutura da Atenção Básica
    estabelecimentos.qt_estab_ab_media,

    -- Recursos Humanos
    medicos.qt_medicos,
    medicos.carga_ambul,

    -- Transferência de Renda
    bolsa_familia.familia_bf,
    bolsa_familia.valor_bf

FROM chave AS c

LEFT JOIN pib_total
    ON c.id_municipio = pib_total.id_municipio
   AND c.ano = pib_total.ano

LEFT JOIN populacao
    ON c.id_municipio = populacao.id_municipio
   AND c.ano = populacao.ano

LEFT JOIN escolas
    ON c.id_municipio = escolas.id_municipio
   AND c.ano = escolas.ano

LEFT JOIN idade_serie
    ON c.id_municipio = idade_serie.id_municipio
   AND c.ano = idade_serie.ano

LEFT JOIN saneamento
    ON c.id_municipio = saneamento.id_municipio
   AND c.ano = saneamento.ano

LEFT JOIN cobertura_medica
    ON c.id_municipio = cobertura_medica.id_municipio
   AND c.ano = cobertura_medica.ano

LEFT JOIN estabelecimentos
    ON c.id_municipio = estabelecimentos.id_municipio
   AND c.ano = estabelecimentos.ano

LEFT JOIN medicos
    ON c.id_municipio = medicos.id_municipio
   AND c.ano = medicos.ano

LEFT JOIN bolsa_familia
    ON c.id_municipio = bolsa_familia.id_municipio
   AND c.ano = bolsa_familia.ano

ORDER BY
    c.id_municipio,
    c.ano;
