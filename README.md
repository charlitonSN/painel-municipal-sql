# Painel municipal com SQL: nove bases públicas em uma consulta

Consultas SQL que escrevi no BigQuery para montar a base de dados do meu TCC em Economia (UFAL). O trabalho avalia o
efeito causal do **Programa Mais Médicos** sobre a saúde dos municípios brasileiros, e para isso eu precisava de um
painel com todos os municípios do país, ano a ano, de 2008 a 2018, reunindo informações de economia, demografia,
educação, saneamento, saúde e transferência de renda.

Essas informações estão espalhadas por vários órgãos (IBGE, INEP, Ministério da Saúde, SNIS, Ministério da
Cidadania), cada um com seu formato e sua periodicidade. Em vez de baixar dezenas de arquivos e juntar tudo à mão,
usei o datalake da [Base dos Dados](https://basedosdados.org/), que disponibiliza essas fontes já tratadas no Google
BigQuery, e escrevi uma consulta que cruza tudo de uma vez.

## O que a consulta entrega

Uma tabela com **uma linha por município e ano** (cerca de 5,5 mil municípios × 11 anos, perto de 61 mil linhas),
pronta para entrar no modelo. Parte das fontes é mensal e grande: a tabela de profissionais do CNES, por exemplo, tem
um registro por profissional, estabelecimento e mês. A consulta resume esses dados no próprio BigQuery e só traz o
resultado agregado.

Alguns pontos do SQL que valem destacar:

- **CTEs para cada fonte.** Cada base vira um bloco `WITH` próprio, com seus filtros e agregações, e o painel final
  só junta os blocos. Fica fácil incluir ou tirar uma variável sem mexer no resto.
- **Chave completa com `UNION DISTINCT`.** A chave do painel junta os pares município-ano de todas as fontes. Assim,
  um município que falta em uma base não some do painel: aparece com aquela variável vazia, e o `LEFT JOIN` cuida do
  resto.
- **Função de janela para dados faltantes.** Na primeira versão, usei julho como mês de referência. Quando julho não
  existia para um município, o `ROW_NUMBER() OVER (PARTITION BY id_municipio, ano ORDER BY ABS(mes - 7))` pega o mês
  mais próximo, e uma coluna de controle (`flag_substituido_*`) marca onde houve troca.
- **Agregação em dois níveis.** Na versão final, conto médicos e estabelecimentos por mês e depois tiro a média do
  ano, o que evita que um mês atípico defina o valor do ano inteiro.
- **Filtros por código.** Escolas públicas (`rede <> '4'` exclui a rede privada), unidades de atenção básica
  (`tipo_unidade` 1, 2, 15 e 71), médicos com CRM que atendem pelo SUS (`tipo_conselho = '71'` e
  `indicador_atende_sus = 1`).

## Bases utilizadas

| Tema | Tabela na Base dos Dados | Fonte original | O que extraí |
|---|---|---|---|
| Economia | `br_ibge_pib.municipio` | IBGE, PIB dos Municípios | PIB municipal |
| Demografia | `br_ibge_populacao.municipio` | IBGE, estimativas de população | população |
| Educação | `br_inep_censo_escolar.escola` | INEP, Censo Escolar | número de escolas públicas |
| Educação | `br_inep_indicadores_educacionais.municipio` | INEP, indicadores educacionais | distorção idade-série no ensino fundamental (rede pública) |
| Saneamento | `br_mdr_snis.municipio_agua_esgoto` | SNIS (Ministério do Desenvolvimento Regional) | população atendida com água e população urbana |
| Saúde | `br_ms_atencao_basica.municipio` | Ministério da Saúde | equipes de atenção básica e de saúde da família, cobertura da atenção básica e da ESF, carga horária de médicos e de enfermagem |
| Saúde | `br_ms_cnes.estabelecimento` | CNES (DATASUS) | unidades de atenção básica |
| Saúde | `br_ms_cnes.profissional` | CNES (DATASUS) | médicos do SUS, carga horária ambulatorial e médicos do Mais Médicos |
| Renda | `br_mc_indicadores.transferencias_municipio` | Ministério da Cidadania | famílias no Bolsa Família e valor pago |

## Arquivos

```
consultas/
├── 01_painel_covariaveis_julho.sql        primeira versão: julho como referência, com troca pelo mês mais próximo
├── 02_painel_covariaveis_media_anual.sql  versão final: média dos meses de cada ano
└── 03_medicos_mais_medicos.sql            médicos do programa por município (dezembro de 2013 a 2018)
```

As duas versões do painel ficaram no repositório porque mostram uma decisão de verdade: comecei com uma "foto" de
julho, vi que alguns municípios não tinham esse mês em certas bases e que o valor de um único mês oscilava muito, e
passei para a média anual.

## Como rodar

1. Crie um projeto no [Google Cloud](https://console.cloud.google.com/) e ative o BigQuery.
2. Abra o editor do BigQuery, cole uma das consultas e execute. As tabelas `basedosdados.*` são públicas; o custo
   da consulta é cobrado no seu projeto.
3. Se preferir trazer o resultado direto para o Python, o pacote `basedosdados` faz isso:

```python
import basedosdados as bd

consulta = open("consultas/02_painel_covariaveis_media_anual.sql", encoding="utf-8").read()
painel = bd.read_sql(consulta, billing_project_id="seu-projeto-no-gcp")
```

O BigQuery cobra pelo volume lido, e as tabelas do CNES são as mais pesadas. Como o armazenamento é por coluna,
selecionar só as colunas necessárias e filtrar o período logo no início de cada bloco já reduz bastante o custo. O
nível gratuito (1 TB lido por mês) costuma bastar para rodar as consultas algumas vezes.

## O que aprendi no caminho

- O código de conselho `'83'` no CNES identifica os médicos do programa que atuavam sem CRM, em geral os
  intercambistas. Mais tarde, comparando com a série oficial do programa, vi que ele capta só parte dos médicos:
  serve como aproximação, não como contagem completa. Na análise final, a identificação dos médicos passou a usar a
  série oficial do Ministério da Saúde.
- Juntar fontes diferentes exige cuidado com a chave. Todas as tabelas da Base dos Dados usam o código IBGE de 7
  dígitos (`id_municipio`), o que facilitou; fora dela, o DATASUS usa 6 dígitos, e a conversão precisa ser feita
  antes de qualquer junção.
- Com o projeto crescendo, a análise principal migrou para R, lendo os microdados direto do DATASUS por trimestre.
  Estas consultas foram o ponto de partida da base e continuam sendo a forma mais rápida de montar um painel
  municipal anual com muitas fontes.

## Autor

Charliton Nogueira, graduando em Economia pela Universidade Federal de Alagoas (UFAL).
