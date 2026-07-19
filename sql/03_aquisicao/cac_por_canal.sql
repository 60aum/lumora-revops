-- ============================================================
-- CAC por Canal
--
-- CORREÇÃO (de auditoria anterior, documentada, NÃO re-testada
-- com resultado bruto nesta conversa): a versão original unia
-- investimento de campanha (granularidade grossa) direto com
-- leads/clientes (granularidade fina) sem pré-agregar, multiplicando
-- o custo por linha duplicada — inflando o CAC em ~35-38x.
-- Esta versão pré-agrega cada lado antes de unir.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.cac_por_canal` AS

WITH custo_por_canal AS (
  -- Agrega o investimento por canal ANTES de qualquer join com leads/clientes
  SELECT
    canal,
    SUM(custo_total) AS investimento_total
  FROM `lumora-revops.lumora.campanhas`
  GROUP BY canal
),

clientes_por_canal AS (
  -- Conta clientes DISTINTOS por canal, isolado, sem tocar em pagamentos/uso_produto
  SELECT
    camp.canal,
    COUNT(DISTINCT cli.lumora_id) AS total_clientes
  FROM `lumora-revops.lumora.campanhas` camp
  JOIN `lumora-revops.lumora.leads` l
    ON l.lumora_id_campanha = camp.lumora_id_campanha
  JOIN `lumora-revops.lumora.clientes` cli
    ON cli.lumora_id = l.lumora_id
  WHERE l.status = 'Cliente'
  GROUP BY camp.canal
)

SELECT
  cp.canal,
  ROUND(cp.investimento_total, 2) AS investimento_total,
  cc.total_clientes,
  ROUND(cp.investimento_total / cc.total_clientes, 2) AS cac
FROM custo_por_canal cp
JOIN clientes_por_canal cc ON cp.canal = cc.canal
ORDER BY cac DESC;

-- Resultado confirmado via tabela do dashboard (Looker Studio):
-- Google Ads: CAC R$ 826,60 (126 clientes)
-- Meta Ads: CAC R$ 1.249,14 (38 clientes)
