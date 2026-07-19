-- ============================================================
-- SOQL de diagnóstico (reconstrução) — usado no Developer Console
-- para confirmar a proporção exata do bug de locale antes de
-- aplicar a correção em massa via Apex.
-- ============================================================

SELECT Id, Name, Valor_Contrato__c,
       (SELECT Amount, StageName FROM Opportunities WHERE StageName = 'Fechado Ganho')
FROM Account
WHERE Valor_Contrato__c != null
ORDER BY Valor_Contrato__c DESC
LIMIT 20
