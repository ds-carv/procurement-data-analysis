-- ==============================================================================
-- Modelagem Dimensional: Camada Gold (Star Schema de Ralph Kimball)
-- Script: 05_create_gold_fact_table.sql
-- Objetivo: Criação da Tabela Fato Consolidada Req-to-Pay (gold.fact_req_to_pay)
-- ==============================================================================

-- 1. Criação da Tabela Fato
DROP TABLE IF EXISTS gold.fact_req_to_pay CASCADE;

CREATE TABLE gold.fact_req_to_pay AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY comp.po_creation_timestamp, comp.purchasing_document_id, comp.item_id) AS fact_key,
    
    -- Chaves Degeneradas de Rastreabilidade Operacional
    comp.purchasing_document_id,
    comp.item_id,
    comp.document_type,
    
    -- Chaves Estrangeiras das Dimensões (Surrogate Keys)
    s.supplier_key,
    c.commodity_key,
    co.company_key,
    cal.date_key AS order_date_key,
    compl.compliance_key,
    
    -- Métricas Financeiras e Quantitativas (Fatos Aditivos)
    comp.po_amount_eur AS spend_amount_eur,
    comp.total_gr_amount_eur,
    comp.total_ir_amount_eur,
    comp.total_paid_amount_eur,
    ROUND((comp.total_ir_amount_eur - comp.po_amount_eur), 2) AS price_variance_eur,
    
    -- Métricas de Ciclo de Vida e Lead Time (em dias)
    comp.pr_to_po_lead_time_days,
    comp.po_to_gr_lead_time_days,
    comp.po_to_ir_lead_time_days,
    
    -- Contadores e Nível de Serviço
    comp.gr_count,
    comp.ir_count,
    comp.price_change_count,
    
    -- Flags Analíticas de Funil e Auditoria
    comp.has_requisition,
    comp.has_goods_receipt,
    comp.has_invoice,
    comp.has_clearing,
    comp.has_price_change,
    comp.has_three_way_match_flow,
    comp.is_maverick_spend,
    comp.is_invoice_before_gr_violation,
    
    -- Timestamps Originais para Auditoria Detalhada
    comp.po_creation_timestamp,
    comp.first_pr_timestamp,
    comp.first_gr_timestamp,
    comp.first_ir_timestamp,
    comp.first_clearing_timestamp,
    
    CURRENT_TIMESTAMP AS _gold_processed_at
FROM silver.compliance_po_summary comp
JOIN gold.dim_supplier s 
    ON comp.vendor_id = s.vendor_id
JOIN gold.dim_commodity c 
    ON COALESCE(comp.spend_area, 'Não Informado') = c.macro_spend_area 
   AND COALESCE(comp.sub_spend_area, 'Não Informado') = c.commodity_group
   AND COALESCE(comp.spend_classification, 'Outros') = c.spend_classification_code
JOIN gold.dim_company co 
    ON comp.company_code = co.company_code
JOIN gold.dim_calendar cal 
    ON comp.po_creation_timestamp::date = cal.full_date
JOIN gold.dim_compliance compl 
    ON comp.compliance_status = compl.compliance_status;

-- 2. Chave Primária e Chaves Estrangeiras
ALTER TABLE gold.fact_req_to_pay ADD PRIMARY KEY (fact_key);

ALTER TABLE gold.fact_req_to_pay 
    ADD CONSTRAINT fk_fact_supplier FOREIGN KEY (supplier_key) REFERENCES gold.dim_supplier(supplier_key),
    ADD CONSTRAINT fk_fact_commodity FOREIGN KEY (commodity_key) REFERENCES gold.dim_commodity(commodity_key),
    ADD CONSTRAINT fk_fact_company FOREIGN KEY (company_key) REFERENCES gold.dim_company(company_key),
    ADD CONSTRAINT fk_fact_calendar FOREIGN KEY (order_date_key) REFERENCES gold.dim_calendar(date_key),
    ADD CONSTRAINT fk_fact_compliance FOREIGN KEY (compliance_key) REFERENCES gold.dim_compliance(compliance_key);

-- 3. Índices Estratégicos para Consultas de BI e Dashboards
CREATE INDEX idx_fact_supplier_key ON gold.fact_req_to_pay(supplier_key);
CREATE INDEX idx_fact_commodity_key ON gold.fact_req_to_pay(commodity_key);
CREATE INDEX idx_fact_company_key ON gold.fact_req_to_pay(company_key);
CREATE INDEX idx_fact_date_key ON gold.fact_req_to_pay(order_date_key);
CREATE INDEX idx_fact_compliance_key ON gold.fact_req_to_pay(compliance_key);
CREATE INDEX idx_fact_maverick ON gold.fact_req_to_pay(is_maverick_spend);
CREATE INDEX idx_fact_po_doc_item ON gold.fact_req_to_pay(purchasing_document_id, item_id);

COMMENT ON TABLE gold.fact_req_to_pay IS 
'Camada Gold: Tabela Fato Consolidada do ciclo Req-to-Pay em nível atômico de item de pedido (251.734 linhas) conectada às 5 dimensões.';
