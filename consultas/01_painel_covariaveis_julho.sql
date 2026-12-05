-- ============================================================
-- PAINEL DE COVARIÁVEIS MUNICIPAIS - REFERÊNCIA EM JULHO
--
-- Banco: Base dos Dados (Google BigQuery)
-- Período: 2008 a 2018
-- Saída: uma linha por município e ano
--
-- Primeira versão do painel. Para as tabelas mensais, usa o
-- mês de julho como foto do ano. Quando julho não existe para
-- o município, pega o mês mais próximo e marca a troca nas
-- colunas flag_substituido_*.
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

        carga_horaria_medica_atencao_basica_tradicional
            AS carga_horaria_med_ab,

        quantidade_equipes_atencao_basica_total
            AS qt_equipe_ab,

        quantidade_equipes_saude_familia
            AS qt_equipe_sf,

        proporcao_cobertura_estrategia_saude_familia
            AS prop_cobert_esf,

        proporcao_cobertura_total_atencao_basica
            AS prop_cobert_ab,

        carga_horaria_enfermagem_atencao_basica_tradicional
            AS c_horaria_enf_ab

    FROM `basedosdados.br_ms_atencao_basica.municipio`

    WHERE ano BETWEEN 2008 AND 2018
      AND mes = 7
      AND id_municipio IS NOT NULL
),

-- ============================================================
-- ESTABELECIMENTOS DA ATENÇÃO BÁSICA
-- Usa julho como referência.
-- Caso julho esteja ausente, utiliza o mês mais próximo.
-- ============================================================
estabelecimentos AS (

    SELECT
        id_municipio,
        ano,
        qt_estab_ab,
        mes AS mes_utilizado_estab,

        CASE
            WHEN mes = 7 THEN 0
            ELSE 1
        END AS flag_substituido_estab

    FROM (

        SELECT
            id_municipio,
            ano,
            mes,

            COUNT(DISTINCT id_estabelecimento_cnes) AS qt_estab_ab,

            ROW_NUMBER() OVER(

                PARTITION BY id_municipio, ano

                ORDER BY
                    ABS(mes - 7),
                    mes DESC

            ) AS ordem

        FROM `basedosdados.br_ms_cnes.estabelecimento`

        WHERE tipo_unidade IN ('1','2','15','71')
          AND ano BETWEEN 2008 AND 2018
          AND id_municipio IS NOT NULL

        GROUP BY
            id_municipio,
            ano,
            mes

    )

    WHERE ordem = 1
),

-- ============================================================
-- MÉDICOS SUS
-- Usa julho como referência.
-- Caso julho esteja ausente, utiliza o mês mais próximo.
-- ============================================================
medicos AS (

    SELECT
        id_municipio,
        ano,
        qt_medicos,
        carga_ambul,
        mes AS mes_utilizado_medicos,

        CASE
            WHEN mes = 7 THEN 0
            ELSE 1
        END AS flag_substituido_medicos

    FROM (

        SELECT
            id_municipio,
            ano,
            mes,

            COUNT(DISTINCT id_registro_conselho) AS qt_medicos,

            SUM(carga_horaria_ambulatorial) AS carga_ambul,

            ROW_NUMBER() OVER(

                PARTITION BY id_municipio, ano

                ORDER BY
                    ABS(mes - 7),
                    mes DESC

            ) AS ordem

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

    WHERE ordem = 1
),

-- ============================================================
-- BOLSA FAMÍLIA
-- ============================================================
bolsa_familia AS (

    SELECT
        id_municipio,
        ano,
        familias_beneficiarias_pbf AS familia_bf

    FROM `basedosdados.br_mc_indicadores.transferencias_municipio`

    WHERE ano BETWEEN 2008 AND 2018
      AND mes = 7
      AND id_municipio IS NOT NULL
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
    estabelecimentos.qt_estab_ab,
    estabelecimentos.mes_utilizado_estab,
    estabelecimentos.flag_substituido_estab,

    -- Recursos Humanos
    medicos.qt_medicos,
    medicos.carga_ambul,
    medicos.mes_utilizado_medicos,
    medicos.flag_substituido_medicos,

    -- Transferência de Renda
    bolsa_familia.familia_bf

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
