-- ============================================================
-- MRR — Receita Recorrente Mensal
-- Calcula receita nova, retida, expandida, contraída e cancelada
-- mês a mês. Pagamento em atraso ainda conta como receita
-- comprometida — só 'cancelado' ou ausência total de linha
-- removem o cliente do MRR daquele mês.
--
-- Correção aplicada: nome divergente da documentação (MMR -> MRR)
-- e filtro de status desatualizado (só 'pago', faltava 'atrasado').
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.MRR` AS

WITH periodo_dados AS (
  -- Último mês real dos dados simulados (nunca CURRENT_DATE())
  SELECT MAX(DATE_TRUNC(mes_referencia, MONTH)) AS ultimo_mes
  FROM `lumora-revops.lumora.pagamentos`
),

clientes_meses AS (
  -- Uma linha por cliente por mês, do início do contrato até o cancelamento
  -- (ou até o último mês real, se ainda ativo)
  SELECT
    c.lumora_id,
    mes
  FROM `lumora-revops.lumora.clientes` c
  CROSS JOIN periodo_dados pd,
  UNNEST(GENERATE_DATE_ARRAY(
    DATE_TRUNC(c.data_contrato, MONTH),
    DATE_TRUNC(COALESCE(c.data_cancelamento, pd.ultimo_mes), MONTH),
    INTERVAL 1 MONTH
  )) AS mes
),

mrr_mensal AS (
  -- Atraso ainda conta como MRR comprometido (problema de cobrança, não churn)
  SELECT
    cm.lumora_id,
    cm.mes AS mes_referencia,
    COALESCE(SUM(p.valor_pago), 0) AS mrr_mes
  FROM clientes_meses cm
  LEFT JOIN `lumora-revops.lumora.pagamentos` p
    ON p.lumora_id = cm.lumora_id
    AND DATE_TRUNC(p.mes_referencia, MONTH) = cm.mes
    AND p.tipo_receita = 'Fixo'
    AND p.status_pagamento IN ('pago', 'atrasado')
  GROUP BY cm.lumora_id, cm.mes
),

mrr_com_lag AS (
  SELECT
    lumora_id,
    mes_referencia,
    mrr_mes,
    LAG(mrr_mes) OVER (PARTITION BY lumora_id ORDER BY mes_referencia) AS mrr_mes_anterior
  FROM mrr_mensal
)

SELECT
  mes_referencia AS mes,  -- DATE nativo (não texto), pra ordenar corretamente em ferramentas de BI

  ROUND(SUM(CASE WHEN mrr_mes_anterior IS NULL AND mrr_mes > 0 THEN mrr_mes ELSE 0 END), 2) AS new_mrr,
  ROUND(SUM(CASE WHEN mrr_mes = 0 AND mrr_mes_anterior > 0 THEN mrr_mes_anterior ELSE 0 END), 2) AS churned_mrr,

  -- Contração: continua pagando, mas menos que mês passado
  ROUND(SUM(CASE
    WHEN mrr_mes > 0 AND mrr_mes_anterior > 0 AND mrr_mes < mrr_mes_anterior
    THEN mrr_mes_anterior - mrr_mes ELSE 0
  END), 2) AS contraction_mrr,

  -- Expansão: continua pagando, e paga mais que mês passado (upsell)
  ROUND(SUM(CASE
    WHEN mrr_mes > mrr_mes_anterior AND mrr_mes_anterior > 0
    THEN mrr_mes - mrr_mes_anterior ELSE 0
  END), 2) AS expansion_mrr,

  ROUND(SUM(CASE WHEN mrr_mes > 0 AND mrr_mes_anterior > 0 THEN mrr_mes ELSE 0 END), 2) AS retained_mrr,

  ROUND(
    SUM(CASE WHEN mrr_mes_anterior IS NULL AND mrr_mes > 0 THEN mrr_mes ELSE 0 END)
    - SUM(CASE WHEN mrr_mes = 0 AND mrr_mes_anterior > 0 THEN mrr_mes_anterior ELSE 0 END)
    - SUM(CASE WHEN mrr_mes > 0 AND mrr_mes_anterior > 0 AND mrr_mes < mrr_mes_anterior THEN mrr_mes_anterior - mrr_mes ELSE 0 END)
  , 2) AS net_new_mrr

FROM mrr_com_lag
GROUP BY mes_referencia
ORDER BY mes_referencia;
