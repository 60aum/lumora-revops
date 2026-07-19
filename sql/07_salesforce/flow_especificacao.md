# Flow de Automação — Especificação

O Flow é configurado visualmente no Flow Builder e não gera um arquivo de
código-fonte legível da mesma forma que Apex. Esta especificação descreve
fielmente a configuração implementada e testada.

| Configuração | Valor |
|---|---|
| Tipo | Record-Triggered Flow |
| Objeto | Opportunity |
| Disparo | Quando um registro é atualizado |
| Condição de entrada | `StageName` = `"Fechado Ganho"` |
| Momento de execução | "Apenas quando um registro é atualizado e cumpre requisitos de condição" (garante que dispara só na transição, não a cada edição) |
| Ação | Atualiza `Account.Status_do_Cliente__c` para `"Ativo"` |

**Teste executado:** Opportunity movida de `Fechado Ganho` → `SQL` → `Fechado Ganho`
novamente, forçando a transição. O status da Account mudou sozinho, sem edição
manual — confirmando que o Flow funciona ponta a ponta.
