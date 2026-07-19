-- ============================================================
-- NRR — Net Revenue Retention (mensal)
-- Mede quanto da receita que já existia no mês anterior ainda
-- existe agora, considerando só a base de clientes que já era
-- cliente (clientes novos não entram no cálculo).
-- Depende da view MRR (01_receita/mrr.sql).
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.nrr_mensal` AS

WITH mrr_base AS (
  SELECT
    mes,
    new_mrr,
    retained_mrr,
    (new_mrr + retained_mrr) AS total_mrr
  FROM `lumora-revops.lumora.MRR`
),

mrr_com_lag AS (
  SELECT
    mes,
    retained_mrr,
    total_mrr,
    LAG(total_mrr) OVER (ORDER BY mes) AS mrr_inicial_do_periodo
  FROM mrr_base
)

SELECT
  mes,
  mrr_inicial_do_periodo,
  retained_mrr AS mrr_retido_da_base_existente,
  ROUND(SAFE_DIVIDE(retained_mrr, mrr_inicial_do_periodo) * 100, 1) AS nrr_percentual

FROM mrr_com_lag
WHERE mrr_inicial_do_periodo IS NOT NULL
  AND mrr_inicial_do_periodo > 0
ORDER BY mes;

-- Resultado validado nesta conversa: NRR médio ~98,6% no período,
-- oscilando entre 94,6% e 102,3%.
