# Lumora — Sistema de Revenue Operations

> Uma fintech B2B fictícia, construída do zero para simular — e resolver — os problemas reais de dado que aparecem em qualquer operação de RevOps: modelagem, funil, retenção, priorização de leads e CRM, todos auditados e corrigidos com o mesmo rigor que se aplicaria a um ambiente de produção real.

**Stack:** BigQuery · SQL · Python (Colab) · Looker Studio · Salesforce Developer Edition · Slack API

---

## Por que este projeto existe

A maioria dos projetos de portfólio mostra uma ferramenta funcionando. Este projeto mostra outra coisa: o processo de descobrir que uma métrica está errada, investigar até a causa raiz, e corrigir — repetido em praticamente toda camada do sistema (SQL, modelagem, CRM, camada de visualização).

Ao longo da construção, **12 problemas reais** foram encontrados e corrigidos — de um `CURRENT_DATE()` usado num dataset congelado até um caso de *data leakage* (vazamento de dado) no modelo de priorização de leads. Cada um está documentado com causa raiz, diagnóstico e correção na [seção de auditoria](#auditoria-de-dados--o-que-realmente-importa-aqui) abaixo.

O dado é 100% simulado (a Lumora não existe) — mas foi tratado com o mesmo padrão de rigor analítico que se aplicaria a um dado real, porque é esse raciocínio, não a origem do dado, que este projeto demonstra.

---

## Sumário

- [A Lumora](#a-lumora)
- [Arquitetura](#arquitetura)
- [O Dataset](#o-dataset)
- [O que foi construído](#o-que-foi-construído)
- [Auditoria de dados — o que realmente importa aqui](#auditoria-de-dados--o-que-realmente-importa-aqui)
- [Salesforce — CRM Real](#salesforce--crm-real)
- [Dashboard executivo](#dashboard-executivo)
- [Resultados finais](#resultados-finais)
- [Lições e checklist preventivo](#lições-e-checklist-preventivo)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Contato](#contato)

---

## A Lumora

A Lumora é uma fintech B2B fictícia que oferece uma plataforma modular de gestão financeira para empresas de médio porte (100-500 funcionários), com três camadas de receita:

| Camada | Tipo | Como funciona |
|---|---|---|
| Mensalidade SaaS | Fixa | R$ 800–3.500/mês, conforme porte e módulos |
| Taxa de transação | Variável | 0,8% do volume financeiro processado na plataforma |
| Comissão de seguros | Variável | 15% sobre apólices corporativas vendidas via parceria de distribuição |

O projeto simula uma operação em um estágio de maturidade específico — base de clientes estabelecida, aquisição de clientes novos estagnada, e um problema estrutural de retenção que só fica visível quando se olha a receita recorrente líquida (NRR), não a receita bruta.

---

## Arquitetura

```
Aquisição (campanhas) → Funil (leads) → Conversão (clientes)
        ↓                                      ↓
   Lead Scoring                         Health Score
        ↓                                      ↓
  Priorização comercial              Retenção / Churn / NRR
        ↓                                      ↓
         Salesforce (CRM)  ←→  BigQuery (Data Warehouse)
                        ↓
              Looker Studio (Dashboard Executivo)
                        ↓
                  Slack (Alertas)
```

**Stack e papel de cada camada:**

| Camada | Ferramenta | Papel |
|---|---|---|
| Data Warehouse | Google BigQuery | Modelagem SQL, todas as métricas |
| Automação | Python (Google Colab) | Geração/correção de dado, alertas de churn |
| CRM | Salesforce Developer Edition | Account/Contact/Opportunity/Apólice + automação via Flow |
| Dashboard | Looker Studio | 4 páginas, conectado direto ao BigQuery |
| Alertas | Slack API | Notificação de clientes em risco |

---

## O Dataset

Sete tabelas, geradas via script Python com seed fixa (reprodutibilidade), simulando 18 meses de operação:

| Tabela | Registros | O que representa |
|---|---|---|
| `campanhas` | 12 | Investimento em mídia paga (Google Ads, Meta Ads) |
| `leads` | 550 | Jornada de cada lead, do primeiro contato à conversão ou perda |
| `clientes` | 200 | Clientes convertidos — entidade central do sistema |
| `uso_produto` | ~2.358 | Comportamento mensal (logins, módulos ativos, transações) |
| `pagamentos` | ~3.237 | Receita mensal, fixa e variável |
| `nps` | ~347 | Satisfação declarada, em 3 momentos da jornada |
| `apolices_seguro` | 75 | Apólices de seguro vendidas via cross-sell |

<details>
<summary><strong>Ver colunas-chave e por que cada uma existe</strong></summary>

- **`leads.data_mql` / `data_sql` / `data_conversao`** — datas de marco cumulativas, independentes do campo `status` (mutuamente exclusivo). Essa distinção foi central em um dos bugs corrigidos (ver auditoria).
- **`clientes.cargo_decisor` / `tamanho_empresa`** — só existem após a conversão. Usados incorretamente em um modelo de scoring pré-conversão, causaram o bug de vazamento de dado mais relevante do projeto.
- **`pagamentos.status_pagamento`** — `pago`, `atrasado` ou `cancelado`. Atraso ainda é receita comprometida (problema de cobrança); cancelamento remove o cliente do MRR. Tratar os dois como equivalentes foi origem de mais de um bug.
- **`uso_produto`** — granularidade mensal por cliente, alimenta 40% do peso do Health Score (a maior dimensão).

</details>

---

## O que foi construído

| Etapa | Entrega |
|---|---|
| Modelagem | Data Warehouse completo no BigQuery, schema revisado sob ótica de RevOps antes da geração do dado |
| Customer Journey Analytics | Funil de conversão, CAC e LTV por canal, Lead Score |
| Health Score | Score de 0-100 em 4 dimensões ponderadas (uso, financeiro, relacionamento, perfil) |
| Automação | Scripts Python de alerta de churn, simulação de avanço de funil |
| Integrações | Alertas automáticos via Slack (Incoming Webhook, testado ponta a ponta) |
| CRM real | Modelagem completa no Salesforce (Account, Contact, Opportunity, objeto customizado de Apólice) + Flow de automação testado |
| Retenção | Métrica de NRR (Net Revenue Retention) mensal |
| Dashboard | 4 páginas executivas no Looker Studio, conectadas em tempo real ao BigQuery |

---

## Auditoria de dados — o que realmente importa aqui

Cada linha da tabela abaixo representa um problema real, encontrado testando o resultado de uma query contra o que fazia sentido de negócio — não um erro de sintaxe, mas uma divergência lógica que só aparece quando alguém tenta *usar* o dado, não só lê-lo.

| # | Problema | Categoria | Correção |
|---|---|---|---|
| 1 | View de MRR publicada com nome divergente da documentação e filtro de status desatualizado | Drift documentação vs. produção | View recriada; validação via `INFORMATION_SCHEMA` |
| 2 | CAC por canal inflado em ~35-38x | Fan-out de JOIN sem pré-agregação | Pré-agregação em CTE isolada |
| 3 | LTV nunca mudava mesmo após correção do dado de origem | Referência temporal não ancorada (`CURRENT_DATE()` em dataset congelado) | Ancorado ao `MAX(data)` real do dataset |
| 4 | Critério de score financeiro matematicamente sempre verdadeiro (`média ≥ mínimo`) | Regra de negócio nunca validada estatisticamente | Substituído por comparação de tendência de pagamento |
| 5 | Health Score capaz de excluir silenciosamente o cliente de maior risco | `JOIN` em vez de `LEFT JOIN` | Convertido, com auditoria de contagem antes/depois |
| 6 | Funil de conversão com mais "clientes" que "leads" (logicamente impossível) | Estado atual confundido com evento cumulativo | Reconstruído com datas de marco em vez de campo `status` |
| **7** | **Lead Score priorizando clientes já convertidos acima de leads ativos** | **Data leakage — campos pós-conversão usados para prever conversão** | **Pilar de fit reconstruído sem dependência de dado futuro; ranking restrito a leads ativos; corte recalibrado por percentil** |
| 8 | Importação no Salesforce multiplicando valores monetários por 100 | Incompatibilidade de locale (separador decimal) | Corrigido em massa via script Apex |
| 9 | Gráficos do dashboard com meses fora de ordem cronológica | Campo de data exposto como texto, não tipo nativo | Views alteradas para expor `DATE` nativo |

O item 7 é o mais relevante tecnicamente — é o mesmo tipo de erro que invalida modelos de machine learning em produção, só que aqui identificado e corrigido numa regra de negócio simples, antes de causar dano.

<details>
<summary><strong>Ver o caso completo do vazamento de dado no Lead Score</strong></summary>

O pilar de "fit" do Lead Score usava `cargo_decisor` e `tamanho_empresa` — dois campos que só existem depois que o lead já é cliente. Resultado: leads já convertidos tinham score médio de **104,9**, contra **47,4** de leads genuinamente ativos, e 95% deles caíam automaticamente na faixa de prioridade máxima — um ranking de priorização comercial promovendo, sem querer, quem já tinha fechado.

A correção removeu qualquer campo pós-conversão do pilar de fit, excluiu clientes já convertidos do ranking (`WHERE data_conversao IS NULL`), e recalibrou o corte de classificação por análise de percentil (`APPROX_QUANTILES`), alinhando a faixa de prioridade máxima a ~25% da base — compatível com a capacidade real de atendimento de um time comercial.

**Resultado pós-correção:** 96 leads em prioridade máxima (27,4%) · 193 em nutrição ativa · 61 frios.

</details>

---

## Salesforce — CRM Real

Além do Data Warehouse em BigQuery, o mesmo modelo de dados foi replicado em um ambiente de CRM real — Salesforce Developer Edition (gratuito) — para demonstrar competência na ferramenta mais comum do mercado de RevOps: modelagem de objetos, importação de dados, automação declarativa e diagnóstico de bugs de integração.

**Modelo de dados implementado:**

| Objeto | Tipo | Espelha |
|---|---|---|
| `Account` | Padrão | `clientes` — com campos customizados e 2 campos Roll-Up Summary calculados a partir das apólices relacionadas |
| `Contact` | Padrão | O decisor de cada cliente |
| `Opportunity` | Padrão, estágios customizados | `leads` — pipeline com estágios Lead Qualificação → MQL → SQL → Fechado Ganho / Fechado Perdido |
| `Apolice_de_Seguro__c` | Customizado | `apolices_seguro` — em relação de **Master-Detail** com Account (não Lookup), decisão deliberada para habilitar os campos de Roll-Up Summary |

**Volume importado:** 200 Accounts · 200 Contacts · 550 Opportunities · 75 Apólices

**Bug encontrado na importação:** uma incompatibilidade de locale (a org está em pt-BR; o Data Import Wizard nativo interpretou o separador decimal incorretamente) multiplicou por 100 os valores monetários de `Account` e `Apolice_de_Seguro__c`. Identificado comparando o campo `Amount` de uma Opportunity já fechada com o `Valor_Contrato__c` da Account correspondente — a mesma régua de auditoria aplicada ao resto do projeto. Corrigido em massa via script Apex (Execute Anonymous).

**Automação testada:** um Record-Triggered Flow que atualiza `Account.Status_do_Cliente__c` para "Ativo" sempre que uma Opportunity muda de estágio para "Fechado Ganho" — testado forçando a transição em um registro real e confirmando a atualização automática, sem edição manual.

Script Apex reconstruído, especificação completa do Flow, e SOQL de diagnóstico: [`sql/07_salesforce/`](./sql/07_salesforce/)

---

## Dashboard executivo

Quatro páginas, conectadas em tempo real ao BigQuery — qualquer atualização na fonte reflete automaticamente:

1. **Visão Executiva** — MRR, NRR, comissão de seguro, clientes ativos/em risco
2. **Pipeline e Funil** — funil de conversão, taxas por etapa, CAC x LTV por canal
3. **Base de Clientes** — distribuição de Health Score, ranking por risco
4. **Lead Scoring** — priorização de leads ativos (já com a correção do item 7 da auditoria)

![Visão Executiva](docs/screenshots/pagina-1-visao-executiva.png)
![Pipeline e Funil](docs/screenshots/pagina-2-pipeline-e-funil.png)
![Base de Clientes](docs/screenshots/pagina-3-base-de-clientes.png)
![Lead Scoring](docs/screenshots/pagina-4-lead-scoring.png)

> As imagens acima só aparecem depois que os 4 arquivos de print forem enviados para `docs/screenshots/` com exatamente esses nomes. Até lá, o GitHub mostra um ícone de imagem quebrada nesse trecho — é esperado.

---

## Resultados finais

| Métrica | Valor |
|---|---|
| MRR (último mês) | R$ 343.889,82 |
| NRR médio no período | ~98,6% (94,6% – 102,3%) |
| Base de clientes saudável | 92,8% (130 de 140 ativos) |
| Clientes em risco de churn | 2 (1,4%) |
| Razão LTV:CAC — Google Ads | ~29:1 |
| Razão LTV:CAC — Meta Ads | ~17,8:1 |
| Leads em prioridade máxima (pós-correção) | 96 de 350 (27,4%) |
| Comissão de seguros (último mês) | R$ 36.190,34 |

O NRR médio de ~98,6%, mesmo com zero contratos novos na segunda metade do período, revela algo mais preciso que "churn generalizado": é um vazamento lento e persistente de receita, não uma sangria abrupta — a base individual está majoritariamente saudável (92,8%), o problema real está em estagnação de aquisição, não em colapso de retenção.

---

## Lições e checklist preventivo

Processo aplicado em todos os 12 casos da auditoria, generalizável para qualquer projeto de dado futuro:

- Ancorar toda lógica temporal ao domínio real do dado, nunca ao relógio do sistema
- Testar estatisticamente toda regra condicional antes de considerá-la pronta (checar distribuição, não só sintaxe)
- Preferir `LEFT JOIN` como padrão ao unir tabelas satélite a uma entidade principal
- Para todo campo em modelo de scoring: "esse dado existiria antes do evento que estou prevendo?"
- Diferenciar estado atual (`status`) de evento histórico (datas de marco) ao modelar jornadas
- Validar o objeto real em produção após qualquer correção — documentação corrigida ≠ produção corrigida
- Verificar tipo e escala de dado em toda fronteira entre sistemas (warehouse → BI → CRM)

---

## Estrutura do repositório

```
lumora/
├── README.md
├── sql/
│   ├── 01_receita/
│   │   ├── mrr.sql
│   │   └── nrr_mensal.sql
│   ├── 02_funil/
│   │   ├── funil_de_conversao.sql
│   │   └── analise_perda_por_etapa.sql
│   ├── 03_aquisicao/
│   │   ├── cac_por_canal.sql
│   │   └── ltv_medio.sql
│   ├── 04_lead_scoring/
│   │   └── lead_score.sql
│   ├── 05_health_score/
│   │   └── health_score.sql
│   ├── 06_seguros/
│   │   ├── comissao_seguro_mensal.sql
│   │   └── comissao_seguro_resumo_mensal.sql
│   └── 07_salesforce/
│       ├── apex_correcao_locale.cls
│       ├── soql_diagnostico.sql
│       └── flow_especificacao.md
└── docs/
    ├── lumora-documentacao-completa.docx
    └── screenshots/
        ├── pagina-1-visao-executiva.png
        ├── pagina-2-pipeline-e-funil.png
        ├── pagina-3-base-de-clientes.png
        └── pagina-4-lead-scoring.png
```

---

## Contato

E-mail: joaaovitorr018@gmail.com
LinkedIn: [linkedin.com/in/joaorevops](https://www.linkedin.com/in/joaorevops)
