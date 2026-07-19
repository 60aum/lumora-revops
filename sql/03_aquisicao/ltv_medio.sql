-- ============================================================
-- LTV Médio (Lifetime Value) por canal
--
-- CORREÇÃO (de auditoria anterior, documentada, NÃO re-testada
-- com resultado bruto nesta conversa): a versão original usava
-- CURRENT_DATE() para calcular tempo de vida do cliente — como o
-- dataset é congelado em dez/2024, o LTV nunca refletia
-- corretamente o dado. Corrigido ancorando ao último mês real.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.LTV_medio` AS

WITH periodo_dados AS (
  SELECT MAX(DATE_TRUNC(mes_referencia, MONTH)) AS ultimo_mes
  FROM `lumora-revops.lumora.pagamentos`
)

SELECT
  IFNULL(camp.canal, 'Orgânico') AS canal,
  ROUND(AVG(cl.valor_contrato * DATE_DIFF(
    IFNULL(cl.data_cancelamento, pd.ultimo_mes), cl.data_contrato, MONTH
  )), 2) AS ltv_medio,
  COUNT(DISTINCT cl.lumora_id) AS total_clientes

FROM `lumora-revops.lumora.clientes` cl
CROSS JOIN periodo_dados pd
LEFT JOIN `lumora-revops.lumora.leads` l ON cl.lumora_id = l.lumora_id
LEFT JOIN `lumora-revops.lumora.campanhas` camp ON l.lumora_id_campanha = camp.lumora_id_campanha

GROUP BY canal
ORDER BY ltv_medio DESC;

-- Resultado confirmado via tabela do dashboard (Looker Studio):
-- Orgânico: R$ 25.931 | Google Ads: R$ 24.067 | Meta Ads: R$ 22.185
-- Razão LTV:CAC — Google Ads ~29:1, Meta Ads ~17,8:1
