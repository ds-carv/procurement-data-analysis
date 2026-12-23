# Dicionário de Métricas e Camada Semântica de KPIs (Procurement & Req-to-Pay)

Este documento formaliza as regras de negócio, as fórmulas analíticas em **DAX (Power BI)** e a sua implementação equivalente em **SQL Puro (PostgreSQL)** para a Camada Gold.

---

## 1. Tabela Comparativa de Medidas: DAX vs. SQL

| Métrica de Negócio | Descrição / Fórmula Conceitual | Medida em DAX (Power BI) | Implementação em SQL (PostgreSQL) |
| :--- | :--- | :--- | :--- |
| **Spend Total (€)** | Soma do valor de todas as ordens de compra emitidas. | `Spend Total = SUM(fact_req_to_pay[spend_amount_eur])` | `SUM(spend_amount_eur)` |
| **Spend sob Gestão (€)** | Valor de compras que passaram por requisição formal prévia. | `Spend Under Mgmt = CALCULATE([Spend Total], fact_req_to_pay[has_requisition] = TRUE())` | `SUM(CASE WHEN has_requisition THEN spend_amount_eur ELSE 0 END)` |
| **% Spend sob Gestão** | Proporção do spend gerenciado formalmente vs. spend total. | `% Spend Under Mgmt = DIVIDE([Spend Under Mgmt], [Spend Total], 0)` | `ROUND(SUM(CASE WHEN has_requisition THEN spend_amount_eur ELSE 0 END) / NULLIF(SUM(spend_amount_eur), 0) * 100, 2)` |
| **Maverick Spend (€)** | Gasto corporativo sem requisição formal prévia (compras selvagens). | `Maverick Spend = CALCULATE([Spend Total], fact_req_to_pay[is_maverick_spend] = TRUE())` | `SUM(CASE WHEN is_maverick_spend THEN spend_amount_eur ELSE 0 END)` |
| **% Maverick Spend** | Proporção de compras fora do processo padrão de suprimentos. | `% Maverick = DIVIDE([Maverick Spend], [Spend Total], 0)` | `ROUND(SUM(CASE WHEN is_maverick_spend THEN spend_amount_eur ELSE 0 END) / NULLIF(SUM(spend_amount_eur), 0) * 100, 2)` |
| **Lead Time PO ➔ GR** | Tempo médio (em dias) entre emissão do pedido e entrega no armazém. | `Avg Delivery Lead Time = AVERAGE(fact_req_to_pay[po_to_gr_lead_time_days])` | `ROUND(AVG(po_to_gr_lead_time_days), 1)` |
| **Lead Time PR ➔ PO** | Tempo médio de aprovação interna (da requisição até a emissão). | `Avg Approval Lead Time = AVERAGE(fact_req_to_pay[pr_to_po_lead_time_days])` | `ROUND(AVG(pr_to_po_lead_time_days), 1)` |
| **Variância de Preço (€)** | Diferença acumulada entre o valor cobrado na fatura e o negociado no pedido. | `Price Variance = SUM(fact_req_to_pay[price_variance_eur])` | `SUM(price_variance_eur)` |
| **Spend Acumulado no Ano (YTD)** | Gasto acumulado mês a mês dentro do mesmo ano fiscal. | `Spend YTD = TOTALYTD([Spend Total], dim_calendar[full_date])` | `SUM(SUM(spend_amount_eur)) OVER (PARTITION BY cal.year ORDER BY cal.month)` |
| **Variação Mês a Mês (MoM %)** | Crescimento ou redução percentual de spend em relação ao mês anterior. | `Spend MoM% = VAR Prev = CALCULATE([Spend Total], DATEADD(dim_calendar[full_date], -1, MONTH)) RETURN DIVIDE([Spend Total] - Prev, Prev, 0)` | `ROUND((monthly_spend - LAG(monthly_spend) OVER (ORDER BY year, month)) / NULLIF(LAG(monthly_spend) OVER (ORDER BY year, month), 0) * 100, 2)` |
| **Taxa Three-Way Match (%)** | Percentual de itens de pedidos que completaram o fluxo PO ➔ GR ➔ INV. | `% Three-Way = DIVIDE(COUNTROWS(FILTER(fact_req_to_pay, [has_three_way_match_flow] = TRUE())), COUNTROWS(fact_req_to_pay), 0)` | `ROUND(COUNT(CASE WHEN has_three_way_match_flow THEN 1 END)::numeric / COUNT(*) * 100, 2)` |

---

## 2. Views Analíticas Disponibilizadas na Camada Gold

1. **`gold.view_kpis_executive_summary`**: Cartões executivos de indicadores globais (Spend Total, % Maverick, Lead Times, Volume de Fornecedores Ativos).
2. **`gold.view_kpis_monthly_trend`**: Série temporal mensal com medidas de Time Intelligence (MoM e YTD Spend).
3. **`gold.view_kpis_supplier_ranking`**: Tabela analítica por fornecedor (Curva ABC, Matriz de Kraljic, Lead Time de entrega e Taxa de Conformidade).
4. **`gold.view_kpis_commodity_breakdown`**: Agrupamento por Macro Área e Grupo de Mercadoria (Diretos vs. Indiretos).
5. **`gold.view_kpis_compliance_funnel`**: Funil de auditoria do ciclo de compras.
