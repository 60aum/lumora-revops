-- ============================================================
-- Comissão de Seguro (detalhe, por cliente e mês)
-- Expande cada apólice em uma linha por mês de vigência, e
-- agrega prêmio e comissão por cliente/mês.
-- Fonte da view de resumo (comissao_seguro_resumo_mensal.sql).
--
-- Não alterada nesta conversa (vem do documento original) —
-- também não foi re-testada isoladamente aqui.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.comissao_seguro_mensal` AS

WITH periodo_dados AS (
  SELECT MAX(mes_referencia) AS ultimo_mes
  FROM `lumora-revops.lumora.pagamentos`
),

apolices_expandidas AS (
  SELECT
    a.lumora_id,
    a.lumora_id_apolice,
    a.tipo_seguro,
    a.seguradora_parceira,
    a.valor_premio_mensal,
    a.taxa_comissao,
    mes AS mes_referencia
  FROM `lumora-revops.lumora.apolices_seguro` a
  CROSS JOIN periodo_dados p,
  UNNEST(GENERATE_DATE_ARRAY(
    DATE_TRUNC(a.data_contratacao, MONTH),
    DATE_TRUNC(IFNULL(a.data_cancelamento, p.ultimo_mes), MONTH),
    INTERVAL 1 MONTH
  )) AS mes
)

SELECT
  lumora_id,
  mes_referencia,
  COUNT(DISTINCT lumora_id_apolice)                  AS apolices_ativas,
  ROUND(SUM(valor_premio_mensal), 2)                 AS premio_total_mes,
  ROUND(SUM(valor_premio_mensal * taxa_comissao), 2) AS comissao_total_mes
FROM apolices_expandidas
GROUP BY lumora_id, mes_referencia
ORDER BY mes_referencia, lumora_id;
