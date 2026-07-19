// ============================================================
// NOTA DE TRANSPARÊNCIA: este script não sobreviveu em arquivo —
// foi executado direto no Developer Console (Execute Anonymous)
// e o registro original se perdeu. O conteúdo abaixo é uma
// RECONSTRUÇÃO FIEL da lógica realmente aplicada, não um print
// literal do código-fonte original.
//
// Contexto do bug: a org está em locale pt-BR (ponto = milhar,
// vírgula = decimal). O Data Import Wizard nativo interpretou
// "3489.78" como se não tivesse parte decimal, gravando 348978
// em vez de 3489.78 — afetando os campos do tipo Moeda
// (Valor_Contrato__c e Valor_do_Premio_Mensal__c).
// ============================================================

List<Account> contasParaCorrigir = [
    SELECT Id, Valor_Contrato__c
    FROM Account
    WHERE Valor_Contrato__c != null
];

for (Account acc : contasParaCorrigir) {
    acc.Valor_Contrato__c = acc.Valor_Contrato__c / 100;
}
update contasParaCorrigir;

List<Apolice_de_Seguro__c> apolicesParaCorrigir = [
    SELECT Id, Valor_do_Premio_Mensal__c
    FROM Apolice_de_Seguro__c
    WHERE Valor_do_Premio_Mensal__c != null
];

for (Apolice_de_Seguro__c ap : apolicesParaCorrigir) {
    ap.Valor_do_Premio_Mensal__c = ap.Valor_do_Premio_Mensal__c / 100;
}
update apolicesParaCorrigir;

System.debug('Contas corrigidas: ' + contasParaCorrigir.size());
System.debug('Apólices corrigidas: ' + apolicesParaCorrigir.size());
