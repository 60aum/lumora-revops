-- ============================================================
-- Funil de Conversão
--
-- CORREÇÃO APLICADA (não confirmada com resultado numérico direto
-- nesta conversa — validar rodando e conferindo antes de publicar):
-- a versão original contava leads pelo campo status (estado atual,
-- mutuamente exclusivo), produzindo total_clientes > total_leads —
-- logicamente impossível. Esta versão usa as datas de marco como
-- indicadores cumulativos, garantindo:
--   total_leads >= total_mql >= total_sql >= total_clientes
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.Funil de conversão` AS

SELECT
  COUNT(*)                                    AS total_leads,
  COUNTIF(data_mql IS NOT NULL)               AS total_mql,
  COUNTIF(data_sql IS NOT NULL)               AS total_sql,
  COUNTIF(data_conversao IS NOT NULL)         AS total_clientes,
  COUNTIF(status = 'Perdido')                 AS total_perdidos,

  ROUND(COUNTIF(data_mql IS NOT NULL)
    / NULLIF(COUNT(*), 0) * 100, 1)           AS taxa_lead_mql,

  ROUND(COUNTIF(data_sql IS NOT NULL)
    / NULLIF(COUNTIF(data_mql IS NOT NULL), 0) * 100, 1) AS taxa_mql_sql,

  ROUND(COUNTIF(data_conversao IS NOT NULL)
    / NULLIF(COUNTIF(data_sql IS NOT NULL), 0) * 100, 1) AS taxa_sql_cliente

FROM `lumora-revops.lumora.leads`;
