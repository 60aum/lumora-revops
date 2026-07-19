-- ============================================================
-- Análise de Perda por Etapa
-- Identifica em qual etapa cada lead perdido parou de avançar,
-- usando as mesmas datas de marco do funil (não um campo de
-- "motivo de perda" separado, que não existe no schema).
--
-- Não foi alterada nesta conversa (já estava correta no
-- documento original) — mas também não foi re-testada aqui.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.analise_perda_por_etapa` AS

SELECT
  CASE
    WHEN data_sql IS NOT NULL THEN 'Perdido como SQL'
    WHEN data_mql IS NOT NULL THEN 'Perdido como MQL'
    ELSE 'Perdido como Lead'
  END AS etapa_perda,
  COUNT(*) AS total_perdidos

FROM `lumora-revops.lumora.leads`
WHERE status = 'Perdido'
GROUP BY etapa_perda
ORDER BY etapa_perda;

-- Resultado observado no dashboard: 68 perdidos como Lead,
-- 35 como MQL, 21 como SQL.
