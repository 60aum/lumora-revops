-- ============================================================
-- Comissão de Seguro (resumo mensal)
-- Agrega a view de detalhe (comissao_seguro_mensal.sql) por mês.
-- Consumida diretamente pelo dashboard executivo.
--
-- CORREÇÃO APLICADA: o campo de mês era exposto como texto
-- formatado (FORMAT_DATE), quebrando a ordenação cronológica na
-- camada de BI. Corrigido para expor DATE nativo.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.comissao_seguro_resumo_mensal` AS
SELECT
  mes_referencia AS mes,  -- DATE nativo
  COUNT(DISTINCT lumora_id)            AS clientes_com_apolice,
  SUM(apolices_ativas)                 AS total_apolices_ativas,
  ROUND(SUM(premio_total_mes), 2)      AS premio_total,
  ROUND(SUM(comissao_total_mes), 2)    AS comissao_total
FROM `lumora-revops.lumora.comissao_seguro_mensal`
GROUP BY mes
ORDER BY mes;

-- Resultado confirmado via card do dashboard (Looker Studio):
-- comissão mensal no último mês do dataset: R$ 36.190,34
