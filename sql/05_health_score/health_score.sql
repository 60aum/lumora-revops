-- ============================================================
-- Health Score
-- Confirmado com resultado real nesta conversa.
--
-- TRÊS CORREÇÕES APLICADAS:
-- 1) CURRENT_DATE() no cálculo de tempo de casa, sempre retornando
--    pontuação máxima (dataset congelado em dez/2024).
-- 2) Critério financeiro matematicamente sempre verdadeiro
--    (média >= mínimo), substituído por comparação de tendência.
-- 3) JOIN capaz de excluir silenciosamente o cliente de maior risco,
--    convertido para LEFT JOIN com COALESCE.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.health_score` AS

WITH

ultimo_mes_por_cliente AS (
  SELECT lumora_id, MAX(mes_referencia) AS ultimo_mes
  FROM `lumora-revops.lumora.uso_produto`
  GROUP BY lumora_id
),

uso_ultimo_mes AS (
  SELECT
    u.lumora_id,
    u.total_logins                     AS logins_ultimo_mes,
    u.total_transacoes                 AS transacoes_ultimo_mes,
    u.volume_transacionado             AS tpv_ultimo_mes,
    CAST(u.modulo_financeiro  AS INT64)
    + CAST(u.modulo_cobranca  AS INT64)
    + CAST(u.modulo_relatorios AS INT64)
    + CAST(u.modulo_integracao AS INT64)
    + CAST(u.modulo_gestao    AS INT64) AS modulos_ultimo_mes
  FROM `lumora-revops.lumora.uso_produto` u
  JOIN ultimo_mes_por_cliente ump
    ON u.lumora_id = ump.lumora_id
   AND u.mes_referencia = ump.ultimo_mes
),

media_uso AS (
  SELECT
    lumora_id,
    AVG(total_logins)         AS media_logins,
    AVG(total_transacoes)     AS media_transacoes,
    AVG(volume_transacionado) AS media_tpv
  FROM `lumora-revops.lumora.uso_produto`
  GROUP BY lumora_id
),

score_uso AS (
  SELECT
    uu.lumora_id,
    ROUND(LEAST(100, GREATEST(0,
      (CASE WHEN mu.media_logins > 0
            THEN LEAST(40, (uu.logins_ultimo_mes / mu.media_logins) * 40)
            ELSE 0 END)
    + (CASE WHEN mu.media_transacoes > 0
            THEN LEAST(40, (uu.transacoes_ultimo_mes / mu.media_transacoes) * 40)
            ELSE 0 END)
    + LEAST(20, uu.modulos_ultimo_mes * 4)
    )), 1) AS nota_uso
  FROM uso_ultimo_mes uu
  JOIN media_uso mu ON uu.lumora_id = mu.lumora_id
),

ultimo_pagamento AS (
  SELECT
    p.lumora_id,
    p.valor_pago AS valor_ultimo_mes
  FROM `lumora-revops.lumora.pagamentos` p
  JOIN (
    SELECT lumora_id, MAX(mes_referencia) AS ultimo_mes
    FROM `lumora-revops.lumora.pagamentos`
    WHERE tipo_receita = 'Fixo'
    GROUP BY lumora_id
  ) um
    ON p.lumora_id = um.lumora_id
   AND p.mes_referencia = um.ultimo_mes
   AND p.tipo_receita = 'Fixo'
),

pagamentos_recentes AS (
  SELECT
    lumora_id,
    COUNTIF(status_pagamento = 'pago' AND tipo_receita = 'Fixo') AS meses_pagos,
    COUNT(CASE WHEN tipo_receita = 'Fixo' THEN 1 END)            AS total_meses,
    AVG(CASE WHEN tipo_receita = 'Fixo' THEN valor_pago END)     AS media_valor
  FROM `lumora-revops.lumora.pagamentos`
  GROUP BY lumora_id
),

score_financeiro AS (
  SELECT
    pr.lumora_id,
    ROUND(LEAST(100, GREATEST(0,
      (pr.meses_pagos / NULLIF(pr.total_meses, 0)) * 60
      -- Tendência: último valor pago vs média histórica do próprio cliente
    + (CASE
        WHEN up.valor_ultimo_mes >= pr.media_valor THEN 40
        WHEN up.valor_ultimo_mes >= pr.media_valor * 0.9 THEN 25
        ELSE 10
      END)
    )), 1) AS nota_financeiro
  FROM pagamentos_recentes pr
  LEFT JOIN ultimo_pagamento up ON pr.lumora_id = up.lumora_id
),

nps_recente AS (
  SELECT lumora_id, MAX(data_feedback) AS ultima_data
  FROM `lumora-revops.lumora.nps`
  GROUP BY lumora_id
),

nps_ultimo AS (
  SELECT n.lumora_id, n.nota_feedback
  FROM `lumora-revops.lumora.nps` n
  JOIN nps_recente nr
    ON n.lumora_id = nr.lumora_id
   AND n.data_feedback = nr.ultima_data
),

score_relacionamento AS (
  SELECT
    c.lumora_id,
    ROUND(LEAST(100, GREATEST(0,
      COALESCE(LEAST(50, GREATEST(0, nu.nota_feedback * 5)), 25)
    + (CASE WHEN c.tem_integracao_ativa = TRUE THEN 30 ELSE 0 END)
    + LEAST(20, c.numero_usuarios_plataforma * 2)
    )), 1) AS nota_relacionamento
  FROM `lumora-revops.lumora.clientes` c
  LEFT JOIN nps_ultimo nu ON c.lumora_id = nu.lumora_id
),

periodo_dados AS (
  SELECT MAX(mes_referencia) AS ultimo_mes
  FROM `lumora-revops.lumora.pagamentos`
),

score_perfil AS (
  SELECT
    cl.lumora_id,
    ROUND(LEAST(100, GREATEST(0,
      (CASE WHEN cl.tamanho_empresa BETWEEN 100 AND 500 THEN 40
            WHEN cl.tamanho_empresa BETWEEN 50 AND 99
              OR cl.tamanho_empresa BETWEEN 501 AND 800 THEN 20
            ELSE 0 END)
    + (CASE WHEN DATE_DIFF(pd.ultimo_mes, cl.data_contrato, MONTH) >= 6
            THEN 30 ELSE 15 END)
    + (CASE WHEN cl.data_ultimo_upsell IS NOT NULL THEN 30 ELSE 0 END)
    )), 1) AS nota_perfil
  FROM `lumora-revops.lumora.clientes` cl
  CROSS JOIN periodo_dados pd
)

SELECT
  c.lumora_id,
  c.status_cliente,
  c.segmento_mercado,
  c.origem_cliente,
  c.valor_contrato,
  COALESCE(su.nota_uso, 0)            AS nota_uso,
  COALESCE(sf.nota_financeiro, 0)     AS nota_financeiro,
  COALESCE(sr.nota_relacionamento, 0) AS nota_relacionamento,
  COALESCE(sp.nota_perfil, 0)         AS nota_perfil,
  ROUND(
    (COALESCE(su.nota_uso, 0)            * 0.40) +
    (COALESCE(sf.nota_financeiro, 0)     * 0.30) +
    (COALESCE(sr.nota_relacionamento, 0) * 0.20) +
    (COALESCE(sp.nota_perfil, 0)         * 0.10)
  , 1) AS health_score,
  CASE
    WHEN ROUND(
      (COALESCE(su.nota_uso, 0) * 0.40) +
      (COALESCE(sf.nota_financeiro, 0) * 0.30) +
      (COALESCE(sr.nota_relacionamento, 0) * 0.20) +
      (COALESCE(sp.nota_perfil, 0) * 0.10), 1) >= 75 THEN 'Saudável'
    WHEN ROUND(
      (COALESCE(su.nota_uso, 0) * 0.40) +
      (COALESCE(sf.nota_financeiro, 0) * 0.30) +
      (COALESCE(sr.nota_relacionamento, 0) * 0.20) +
      (COALESCE(sp.nota_perfil, 0) * 0.10), 1) >= 50 THEN 'Atenção'
    ELSE 'Risco de churn'
  END AS classificacao_risco

FROM `lumora-revops.lumora.clientes` c
LEFT JOIN score_uso            su ON c.lumora_id = su.lumora_id
LEFT JOIN score_financeiro     sf ON c.lumora_id = sf.lumora_id
LEFT JOIN score_relacionamento sr ON c.lumora_id = sr.lumora_id
LEFT JOIN score_perfil         sp ON c.lumora_id = sp.lumora_id

WHERE c.status_cliente = 'Ativo'
ORDER BY health_score ASC;

-- Resultado validado nesta conversa:
-- 130 clientes Saudáveis (92,8%) | 8 em Atenção | 2 em Risco de churn
