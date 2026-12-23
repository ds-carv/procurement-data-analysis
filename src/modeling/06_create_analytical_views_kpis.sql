-- ==============================================================================
-- Camada Semântica de Métricas: Camada Gold
-- Script: 06_create_analytical_views_kpis.sql
-- Objetivo: Criação de Views Analíticas com KPIs de Procurement e medidas
--           equivalentes ao DAX implementadas em SQL nativo no PostgreSQL.
-- ==============================================================================

-- 1. VIEW: Resumo Executivo C-Level (Cards e KPIs Globais)
CREATE OR REPLACE VIEW gold.view_kpis_executive_summary AS
SELECT 
    COUNT(*) AS total_po_items,
    COUNT(DISTINCT f.purchasing_document_id) AS total_purchase_orders,
    COUNT(DISTINCT f.supplier_key) AS active_suppliers_count,
    COUNT(DISTINCT f.commodity_key) AS active_commodities_count,
    
    -- Spend Total
    SUM(f.spend_amount_eur) AS total_spend_eur,
    
    -- Spend sob Gestão (com requisição prévia)
    SUM(CASE WHEN f.has_requisition THEN f.spend_amount_eur ELSE 0 END) AS spend_under_management_eur,
    ROUND(SUM(CASE WHEN f.has_requisition THEN f.spend_amount_eur ELSE 0 END) / NULLIF(SUM(f.spend_amount_eur), 0) * 100, 2) AS spend_under_management_pct,
    
    -- Maverick Spend (sem requisição prévia)
    SUM(CASE WHEN f.is_maverick_spend THEN f.spend_amount_eur ELSE 0 END) AS maverick_spend_eur,
    ROUND(SUM(CASE WHEN f.is_maverick_spend THEN f.spend_amount_eur ELSE 0 END) / NULLIF(SUM(f.spend_amount_eur), 0) * 100, 2) AS maverick_spend_pct,
    
    -- Eficiência Operacional e Lead Times Médios (dias)
    ROUND(AVG(f.pr_to_po_lead_time_days), 1) AS avg_approval_lead_time_days,
    ROUND(AVG(f.po_to_gr_lead_time_days), 1) AS avg_delivery_lead_time_days,
    ROUND(AVG(f.po_to_ir_lead_time_days), 1) AS avg_invoice_lead_time_days,
    
    -- Taxa Three-Way Match (%)
    ROUND(COUNT(CASE WHEN f.has_three_way_match_flow THEN 1 END)::numeric / COUNT(*) * 100, 2) AS three_way_match_rate_pct,
    
    -- Variância Total de Preço pós-emissão (€)
    SUM(f.price_variance_eur) AS total_price_variance_eur
FROM gold.fact_req_to_pay f;

COMMENT ON VIEW gold.view_kpis_executive_summary IS 
'Camada Gold: Resumo Executivo C-Level com cartões globais de Spend, Maverick e Lead Times.';

-- 2. VIEW: Série Temporal Mensal com Time Intelligence (MoM% e YTD)
CREATE OR REPLACE VIEW gold.view_kpis_monthly_trend AS
WITH monthly_raw AS (
    SELECT 
        cal.year,
        cal.month,
        cal.month_year,
        cal.quarter_name,
        COUNT(*) AS po_items_count,
        COUNT(DISTINCT f.purchasing_document_id) AS orders_count,
        SUM(f.spend_amount_eur) AS monthly_spend_eur,
        SUM(CASE WHEN f.is_maverick_spend THEN f.spend_amount_eur ELSE 0 END) AS monthly_maverick_spend_eur,
        ROUND(AVG(f.po_to_gr_lead_time_days), 1) AS avg_delivery_lead_time_days
    FROM gold.fact_req_to_pay f
    JOIN gold.dim_calendar cal ON f.order_date_key = cal.date_key
    GROUP BY cal.year, cal.month, cal.month_year, cal.quarter_name
)
SELECT 
    m.year,
    m.month,
    m.month_year,
    m.quarter_name,
    m.po_items_count,
    m.orders_count,
    m.monthly_spend_eur,
    
    -- Time Intelligence: Spend Acumulado no Ano (YTD)
    SUM(m.monthly_spend_eur) OVER (PARTITION BY m.year ORDER BY m.month) AS ytd_spend_eur,
    
    -- Time Intelligence: Variação Percentual Mês a Mês (MoM %)
    ROUND(
        (m.monthly_spend_eur - LAG(m.monthly_spend_eur) OVER (ORDER BY m.year, m.month)) 
        / NULLIF(LAG(m.monthly_spend_eur) OVER (ORDER BY m.year, m.month), 0) * 100, 
        2
    ) AS spend_mom_pct,
    
    m.monthly_maverick_spend_eur,
    ROUND(m.monthly_maverick_spend_eur / NULLIF(m.monthly_spend_eur, 0) * 100, 2) AS maverick_spend_pct,
    m.avg_delivery_lead_time_days
FROM monthly_raw m
ORDER BY m.year, m.month;

COMMENT ON VIEW gold.view_kpis_monthly_trend IS 
'Camada Gold: Série temporal mensal de compras com medidas DAX implementadas em SQL (YTD, MoM e médias ponderadas).';

-- 3. VIEW: Ranking de Fornecedores com Curva ABC e Kraljic
CREATE OR REPLACE VIEW gold.view_kpis_supplier_ranking AS
SELECT 
    s.supplier_key,
    s.supplier_name_fictional,
    s.fictional_tax_id,
    s.abc_classification,
    s.kraljic_category,
    COUNT(f.fact_key) AS total_items_bought,
    COUNT(DISTINCT f.purchasing_document_id) AS total_orders,
    SUM(f.spend_amount_eur) AS total_spend_eur,
    ROUND(SUM(f.spend_amount_eur) / (SELECT SUM(spend_amount_eur) FROM gold.fact_req_to_pay) * 100, 2) AS spend_share_pct,
    ROUND(AVG(f.po_to_gr_lead_time_days), 1) AS avg_delivery_lead_time_days,
    ROUND(COUNT(CASE WHEN f.has_goods_receipt THEN 1 END)::numeric / COUNT(*) * 100, 2) AS fulfillment_rate_pct,
    ROUND(COUNT(CASE WHEN f.is_maverick_spend THEN 1 END)::numeric / COUNT(*) * 100, 2) AS maverick_ratio_pct
FROM gold.fact_req_to_pay f
JOIN gold.dim_supplier s ON f.supplier_key = s.supplier_key
GROUP BY s.supplier_key, s.supplier_name_fictional, s.fictional_tax_id, s.abc_classification, s.kraljic_category
ORDER BY total_spend_eur DESC;

COMMENT ON VIEW gold.view_kpis_supplier_ranking IS 
'Camada Gold: Tabela de fornecedores classificados por Curva ABC, Matriz de Kraljic e Nível de Serviço.';

-- 4. VIEW: Desempenho por Categoria e Grupo de Mercadoria
CREATE OR REPLACE VIEW gold.view_kpis_commodity_breakdown AS
SELECT 
    c.macro_spend_area,
    c.commodity_group,
    c.spend_classification_desc,
    COUNT(f.fact_key) AS po_items_count,
    COUNT(DISTINCT f.purchasing_document_id) AS orders_count,
    SUM(f.spend_amount_eur) AS total_spend_eur,
    ROUND(SUM(f.spend_amount_eur) / (SELECT SUM(spend_amount_eur) FROM gold.fact_req_to_pay) * 100, 2) AS spend_share_pct,
    ROUND(AVG(f.spend_amount_eur), 2) AS avg_item_price_eur,
    ROUND(AVG(f.po_to_gr_lead_time_days), 1) AS avg_delivery_lead_time_days,
    ROUND(COUNT(CASE WHEN f.is_maverick_spend THEN 1 END)::numeric / COUNT(*) * 100, 2) AS maverick_ratio_pct
FROM gold.fact_req_to_pay f
JOIN gold.dim_commodity c ON f.commodity_key = c.commodity_key
GROUP BY c.macro_spend_area, c.commodity_group, c.spend_classification_desc
ORDER BY total_spend_eur DESC;

COMMENT ON VIEW gold.view_kpis_commodity_breakdown IS 
'Camada Gold: Distribuição de gastos por Macro Famílias e Grupos de Mercadoria Diretos vs Indiretos.';

-- 5. VIEW: Funil de Conformidade e Auditoria do Ciclo Req-to-Pay
CREATE OR REPLACE VIEW gold.view_kpis_compliance_funnel AS
SELECT 
    compl.compliance_key,
    compl.compliance_status,
    compl.risk_level,
    compl.governance_action,
    COUNT(f.fact_key) AS items_count,
    ROUND(COUNT(f.fact_key)::numeric / (SELECT COUNT(*) FROM gold.fact_req_to_pay) * 100, 2) AS volume_share_pct,
    SUM(f.spend_amount_eur) AS total_spend_eur,
    ROUND(SUM(f.spend_amount_eur) / (SELECT SUM(spend_amount_eur) FROM gold.fact_req_to_pay) * 100, 2) AS spend_share_pct
FROM gold.fact_req_to_pay f
JOIN gold.dim_compliance compl ON f.compliance_key = compl.compliance_key
GROUP BY compl.compliance_key, compl.compliance_status, compl.risk_level, compl.governance_action
ORDER BY total_spend_eur DESC;

COMMENT ON VIEW gold.view_kpis_compliance_funnel IS 
'Camada Gold: Funil de Auditoria e Governança de Compras com níveis de risco associados.';
