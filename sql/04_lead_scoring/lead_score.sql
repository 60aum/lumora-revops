-- ============================================================
-- Lead Score
--
-- CORREÇÃO MAIS RELEVANTE DO PROJETO — confirmada com resultado
-- real nesta conversa: a versão original usava cargo_decisor e
-- tamanho_empresa (campos que só existem após a conversão) no
-- pilar de fit — um caso de DATA LEAKAGE. Leads já convertidos
-- recebiam score médio de 104,9 contra 47,4 dos leads ativos, e
-- 95% caíam automaticamente em "prioridade máxima".
--
-- Esta versão remove a dependência de dado pós-conversão, exclui
-- quem já converteu do ranking, e recalibra o corte por percentil.
-- ============================================================

CREATE OR REPLACE VIEW `lumora-revops.lumora.lead_score` AS

SELECT
  l.lumora_id,
  l.nicho_empresa,
  l.fonte_especifica,
  l.status,

  (
    -- Fit: só critério disponível desde a entrada do lead, sem depender de conversão
    CASE WHEN l.nicho_empresa IN ('Financeiro','Varejo') THEN 25 ELSE 0 END

    -- Interesse
    + CASE WHEN l.assistiu_demo = TRUE THEN 20 ELSE 0 END
    + CASE WHEN l.entrou_em_contato = TRUE THEN 15 ELSE 0 END
    + CASE WHEN l.emails_abertos >= 3 THEN 10 ELSE 0 END
    + CASE WHEN l.emails_respondidos >= 1 THEN 15 ELSE 0 END
    + CASE WHEN l.fonte_especifica = 'Indicação' THEN 15 ELSE 0 END
    + CASE WHEN l.data_mql IS NOT NULL
        AND DATE_DIFF(IFNULL(l.data_sql, l.data_mql), l.data_entrada, DAY) < 30 THEN 10
        ELSE 0 END
  ) AS score_total,

  CASE
    WHEN (
      CASE WHEN l.nicho_empresa IN ('Financeiro','Varejo') THEN 25 ELSE 0 END
      + CASE WHEN l.assistiu_demo = TRUE THEN 20 ELSE 0 END
      + CASE WHEN l.entrou_em_contato = TRUE THEN 15 ELSE 0 END
      + CASE WHEN l.emails_abertos >= 3 THEN 10 ELSE 0 END
      + CASE WHEN l.emails_respondidos >= 1 THEN 15 ELSE 0 END
      + CASE WHEN l.fonte_especifica = 'Indicação' THEN 15 ELSE 0 END
      + CASE WHEN l.data_mql IS NOT NULL
          AND DATE_DIFF(IFNULL(l.data_sql, l.data_mql), l.data_entrada, DAY) < 30 THEN 10
          ELSE 0 END
    ) >= 65 THEN 'SQL — Prioridade máxima'
    WHEN (
      CASE WHEN l.nicho_empresa IN ('Financeiro','Varejo') THEN 25 ELSE 0 END
      + CASE WHEN l.assistiu_demo = TRUE THEN 20 ELSE 0 END
      + CASE WHEN l.entrou_em_contato = TRUE THEN 15 ELSE 0 END
      + CASE WHEN l.emails_abertos >= 3 THEN 10 ELSE 0 END
      + CASE WHEN l.emails_respondidos >= 1 THEN 15 ELSE 0 END
      + CASE WHEN l.fonte_especifica = 'Indicação' THEN 15 ELSE 0 END
      + CASE WHEN l.data_mql IS NOT NULL
          AND DATE_DIFF(IFNULL(l.data_sql, l.data_mql), l.data_entrada, DAY) < 30 THEN 10
          ELSE 0 END
    ) >= 25 THEN 'MQL — Nutrição ativa'
    ELSE 'Lead frio — Nutrição passiva'
  END AS classificacao

FROM `lumora-revops.lumora.leads` l
WHERE l.data_conversao IS NULL  -- exclui quem já converteu do ranking de priorização comercial
ORDER BY score_total DESC;

-- Resultado validado nesta conversa (pós-correção):
-- 96 leads em prioridade máxima (27,4%) | 193 em nutrição ativa | 61 frios
-- Corte de 65 pontos calibrado via APPROX_QUANTILES (~25% da base ativa)
