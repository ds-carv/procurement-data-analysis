-- ==============================================================================
-- Pipeline de Conformidade e Governança: Camada Silver
-- Dataset: BPI Challenge 2019 (Req-to-Pay / Purchase-to-Pay)
-- Objetivo: Identificar violações de Three-Way Matching, Maverick Spend
--           e alterações de preço pós-emissão em nível de item de pedido.
-- ==============================================================================

-- 1. Criação da Tabela de Auditoria Consolidada por Item de Pedido
DROP TABLE IF EXISTS silver.compliance_po_summary CASCADE;

CREATE TABLE silver.compliance_po_summary AS
WITH pr_agg AS (
    SELECT 
        purchasing_document_id,
        item_id,
        MIN(pr_creation_timestamp) AS first_pr_timestamp,
        MAX(pr_estimated_amount_eur) AS pr_estimated_amount_eur
    FROM silver.stg_purchase_requisitions
    GROUP BY purchasing_document_id, item_id
),
gr_agg AS (
    SELECT 
        purchasing_document_id,
        item_id,
        MIN(gr_receipt_timestamp) AS first_gr_timestamp,
        MAX(gr_receipt_timestamp) AS last_gr_timestamp,
        SUM(gr_amount_eur) AS total_gr_amount_eur,
        COUNT(*) AS gr_count
    FROM silver.stg_goods_receipts
    GROUP BY purchasing_document_id, item_id
),
ir_agg AS (
    SELECT 
        purchasing_document_id,
        item_id,
        MIN(ir_receipt_timestamp) AS first_ir_timestamp,
        MAX(ir_receipt_timestamp) AS last_ir_timestamp,
        SUM(ir_invoice_amount_eur) AS total_ir_amount_eur,
        COUNT(*) AS ir_count
    FROM silver.stg_invoice_receipts
    GROUP BY purchasing_document_id, item_id
),
clearing_agg AS (
    SELECT 
        purchasing_document_id,
        item_id,
        MIN(clearing_payment_timestamp) AS first_clearing_timestamp,
        SUM(paid_amount_eur) AS total_paid_amount_eur,
        COUNT(*) AS clearing_count
    FROM silver.stg_invoice_clearings
    GROUP BY purchasing_document_id, item_id
),
pc_agg AS (
    SELECT 
        purchasing_document_id,
        item_id,
        COUNT(*) AS price_change_count,
        MIN(price_change_timestamp) AS first_price_change_timestamp
    FROM silver.stg_price_changes
    GROUP BY purchasing_document_id, item_id
)
SELECT 
    po.purchasing_document_id,
    po.item_id,
    po.vendor_id,
    po.company_code,
    po.spend_area,
    po.sub_spend_area,
    po.spend_classification,
    po.document_type,
    po.spend_amount_eur AS po_amount_eur,
    po.po_creation_timestamp,
    po.is_gr_based_invoice_verification,
    po.is_goods_receipt_required,

    -- Indicadores de Requisição (PR)
    (pr.purchasing_document_id IS NOT NULL) AS has_requisition,
    pr.first_pr_timestamp,
    CASE 
        WHEN pr.first_pr_timestamp IS NOT NULL 
        THEN ROUND(EXTRACT(EPOCH FROM (po.po_creation_timestamp - pr.first_pr_timestamp)) / 86400.0, 2)
        ELSE NULL 
    END AS pr_to_po_lead_time_days,

    -- Indicadores de Recebimento de Mercadoria (GR)
    (gr.purchasing_document_id IS NOT NULL) AS has_goods_receipt,
    gr.first_gr_timestamp,
    COALESCE(gr.total_gr_amount_eur, 0) AS total_gr_amount_eur,
    COALESCE(gr.gr_count, 0) AS gr_count,
    CASE 
        WHEN gr.first_gr_timestamp IS NOT NULL 
        THEN ROUND(EXTRACT(EPOCH FROM (gr.first_gr_timestamp - po.po_creation_timestamp)) / 86400.0, 2)
        ELSE NULL 
    END AS po_to_gr_lead_time_days,

    -- Indicadores de Fatura Fiscal (IR)
    (ir.purchasing_document_id IS NOT NULL) AS has_invoice,
    ir.first_ir_timestamp,
    COALESCE(ir.total_ir_amount_eur, 0) AS total_ir_amount_eur,
    COALESCE(ir.ir_count, 0) AS ir_count,
    CASE 
        WHEN ir.first_ir_timestamp IS NOT NULL 
        THEN ROUND(EXTRACT(EPOCH FROM (ir.first_ir_timestamp - po.po_creation_timestamp)) / 86400.0, 2)
        ELSE NULL 
    END AS po_to_ir_lead_time_days,

    -- Indicadores de Compensação e Pagamento
    (cl.purchasing_document_id IS NOT NULL) AS has_clearing,
    cl.first_clearing_timestamp,
    COALESCE(cl.total_paid_amount_eur, 0) AS total_paid_amount_eur,

    -- Indicadores de Alteração de Preço
    COALESCE(pc.price_change_count, 0) > 0 AS has_price_change,
    COALESCE(pc.price_change_count, 0) AS price_change_count,

    -- Regra de Três Vias (Three-Way Match)
    (gr.purchasing_document_id IS NOT NULL AND ir.purchasing_document_id IS NOT NULL) AS has_three_way_match_flow,

    -- Violação de Faturamento Anterior ao Recebimento (GR-based verification)
    (
        po.is_gr_based_invoice_verification = TRUE 
        AND ir.first_ir_timestamp IS NOT NULL 
        AND gr.first_gr_timestamp IS NOT NULL 
        AND ir.first_ir_timestamp < gr.first_gr_timestamp
    ) AS is_invoice_before_gr_violation,

    -- Compra Maverick (Sem requisição prévia de compras)
    (pr.purchasing_document_id IS NULL) AS is_maverick_spend,

    -- Classificação do Status de Conformidade de Compras (Padronizado em ASCII limpo)
    CASE 
        WHEN (po.is_gr_based_invoice_verification = TRUE 
              AND ir.first_ir_timestamp IS NOT NULL 
              AND gr.first_gr_timestamp IS NOT NULL 
              AND ir.first_ir_timestamp < gr.first_gr_timestamp)
            THEN 'Violacao Three-Way (Fatura antes de GR)'
        WHEN COALESCE(pc.price_change_count, 0) > 0 
            THEN 'Preco Alterado Pos-Emissao'
        WHEN pr.purchasing_document_id IS NULL 
            THEN 'Maverick Spend (Sem Requisicao Previa)'
        ELSE 'Conforme (Processo Padrao)'
    END AS compliance_status,

    CURRENT_TIMESTAMP AS _compliance_calculated_at
FROM silver.stg_purchase_orders po
LEFT JOIN pr_agg pr 
    ON po.purchasing_document_id = pr.purchasing_document_id AND po.item_id = pr.item_id
LEFT JOIN gr_agg gr 
    ON po.purchasing_document_id = gr.purchasing_document_id AND po.item_id = gr.item_id
LEFT JOIN ir_agg ir 
    ON po.purchasing_document_id = ir.purchasing_document_id AND po.item_id = ir.item_id
LEFT JOIN clearing_agg cl 
    ON po.purchasing_document_id = cl.purchasing_document_id AND po.item_id = cl.item_id
LEFT JOIN pc_agg pc 
    ON po.purchasing_document_id = pc.purchasing_document_id AND po.item_id = pc.item_id;

-- Índices de Alta Performance
ALTER TABLE silver.compliance_po_summary 
ADD PRIMARY KEY (purchasing_document_id, item_id);

CREATE INDEX idx_comp_status ON silver.compliance_po_summary(compliance_status);
CREATE INDEX idx_comp_maverick ON silver.compliance_po_summary(is_maverick_spend);
CREATE INDEX idx_comp_vendor ON silver.compliance_po_summary(vendor_id);
CREATE INDEX idx_comp_spend_area ON silver.compliance_po_summary(spend_area);

COMMENT ON TABLE silver.compliance_po_summary IS 
'Camada Silver: Tabela consolidada de auditoria de conformidade em compras (Three-Way Matching, Maverick Spend e Lead Times).';
