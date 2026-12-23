-- ==============================================================================
-- Pipeline de Transformação: Camada Silver (Cleansed & Conformed)
-- Dataset: BPI Challenge 2019 (Req-to-Pay / Purchase-to-Pay)
-- Objetivo: Higienização, tipificação rigorosa e padronização de nomenclatura
--           para as tabelas centrais do ciclo de compras.
-- ==============================================================================

-- 1. Garantir que o schema silver existe
CREATE SCHEMA IF NOT EXISTS silver;

-- 2. Tabela Silver: Ordens de Compra (PO - Purchase Order Items)
DROP TABLE IF EXISTS silver.stg_purchase_orders CASCADE;
CREATE TABLE silver.stg_purchase_orders AS
SELECT 
    TRIM(case_purchasing_document) AS purchasing_document_id,
    TRIM(case_item) AS item_id,
    TRIM(case_vendor) AS vendor_id,
    TRIM(case_company) AS company_code,
    TRIM(case_spend_area_text) AS spend_area,
    TRIM(case_sub_spend_area_text) AS sub_spend_area,
    TRIM(case_spend_classification_text) AS spend_classification,
    TRIM(case_document_type) AS document_type,
    TRIM("case_purch._doc._category_name") AS doc_category_name,
    TRIM(case_item_type) AS item_type,
    TRIM(case_item_category) AS item_category,
    ROUND("cumulative_net_worth_(eur)"::numeric, 2) AS spend_amount_eur,
    time_timestamp AS po_creation_timestamp,
    "case_gr_based_inv._verif." AS is_gr_based_invoice_verification,
    case_goods_receipt AS is_goods_receipt_required,
    TRIM(case_source) AS source_system,
    TRIM("user") AS user_id,
    TRIM(org_resource) AS org_resource,
    CURRENT_TIMESTAMP AS _silver_processed_at
FROM bronze.raw_create_purchase_order_item
WHERE case_purchasing_document IS NOT NULL 
  AND case_item IS NOT NULL;

-- Índices e Chave Primária
ALTER TABLE silver.stg_purchase_orders 
ADD PRIMARY KEY (purchasing_document_id, item_id);

CREATE INDEX idx_silver_po_vendor ON silver.stg_purchase_orders(vendor_id);
CREATE INDEX idx_silver_po_company ON silver.stg_purchase_orders(company_code);
CREATE INDEX idx_silver_po_timestamp ON silver.stg_purchase_orders(po_creation_timestamp);

COMMENT ON TABLE silver.stg_purchase_orders IS 
'Camada Silver: Itens das Ordens de Compra (PO) higienizados, tipificados e deduplicados por purchasing_document_id e item_id.';

-- 3. Tabela Silver: Requisições de Compra (PR - Purchase Requisitions)
DROP TABLE IF EXISTS silver.stg_purchase_requisitions CASCADE;
CREATE TABLE silver.stg_purchase_requisitions AS
SELECT 
    TRIM(case_purchasing_document) AS purchasing_document_id,
    TRIM(case_item) AS item_id,
    time_timestamp AS pr_creation_timestamp,
    TRIM("user") AS user_id,
    TRIM(org_resource) AS org_resource,
    ROUND("cumulative_net_worth_(eur)"::numeric, 2) AS pr_estimated_amount_eur,
    CURRENT_TIMESTAMP AS _silver_processed_at
FROM bronze.raw_create_purchase_requisition_item
WHERE case_purchasing_document IS NOT NULL 
  AND case_item IS NOT NULL;

CREATE INDEX idx_silver_pr_doc_item ON silver.stg_purchase_requisitions(purchasing_document_id, item_id);

COMMENT ON TABLE silver.stg_purchase_requisitions IS 
'Camada Silver: Requisições de Compra com data de solicitação e valor estimado orçado.';

-- 4. Tabela Silver: Recebimento de Mercadorias (GR - Goods Receipts)
DROP TABLE IF EXISTS silver.stg_goods_receipts CASCADE;
CREATE TABLE silver.stg_goods_receipts AS
SELECT 
    TRIM(case_purchasing_document) AS purchasing_document_id,
    TRIM(case_item) AS item_id,
    time_timestamp AS gr_receipt_timestamp,
    TRIM("user") AS user_id,
    TRIM(org_resource) AS org_resource,
    ROUND("cumulative_net_worth_(eur)"::numeric, 2) AS gr_amount_eur,
    CURRENT_TIMESTAMP AS _silver_processed_at
FROM bronze.raw_record_goods_receipt
WHERE case_purchasing_document IS NOT NULL 
  AND case_item IS NOT NULL;

CREATE INDEX idx_silver_gr_doc_item ON silver.stg_goods_receipts(purchasing_document_id, item_id);

COMMENT ON TABLE silver.stg_goods_receipts IS 
'Camada Silver: Registros de recebimento de mercadorias no armazém/almoxarifado.';

-- 5. Tabela Silver: Registro de Faturas (IR - Invoice Receipts)
DROP TABLE IF EXISTS silver.stg_invoice_receipts CASCADE;
CREATE TABLE silver.stg_invoice_receipts AS
SELECT 
    TRIM(case_purchasing_document) AS purchasing_document_id,
    TRIM(case_item) AS item_id,
    time_timestamp AS ir_receipt_timestamp,
    TRIM("user") AS user_id,
    TRIM(org_resource) AS org_resource,
    ROUND("cumulative_net_worth_(eur)"::numeric, 2) AS ir_invoice_amount_eur,
    CURRENT_TIMESTAMP AS _silver_processed_at
FROM bronze.raw_record_invoice_receipt
WHERE case_purchasing_document IS NOT NULL 
  AND case_item IS NOT NULL;

CREATE INDEX idx_silver_ir_doc_item ON silver.stg_invoice_receipts(purchasing_document_id, item_id);

COMMENT ON TABLE silver.stg_invoice_receipts IS 
'Camada Silver: Faturas de fornecedores registradas no Contas a Pagar.';

-- 6. Tabela Silver: Pagamentos e Compensações de Faturas (Clear Invoices)
DROP TABLE IF EXISTS silver.stg_invoice_clearings CASCADE;
CREATE TABLE silver.stg_invoice_clearings AS
SELECT 
    TRIM(case_purchasing_document) AS purchasing_document_id,
    TRIM(case_item) AS item_id,
    time_timestamp AS clearing_payment_timestamp,
    TRIM("user") AS user_id,
    TRIM(org_resource) AS org_resource,
    ROUND("cumulative_net_worth_(eur)"::numeric, 2) AS paid_amount_eur,
    CURRENT_TIMESTAMP AS _silver_processed_at
FROM bronze.raw_clear_invoice
WHERE case_purchasing_document IS NOT NULL 
  AND case_item IS NOT NULL;

CREATE INDEX idx_silver_clearing_doc_item ON silver.stg_invoice_clearings(purchasing_document_id, item_id);

COMMENT ON TABLE silver.stg_invoice_clearings IS 
'Camada Silver: Compensações financeiras e pagamentos efetivados aos fornecedores.';

-- 7. Tabela Silver: Histórico de Alterações de Preço (Price Changes)
DROP TABLE IF EXISTS silver.stg_price_changes CASCADE;
CREATE TABLE silver.stg_price_changes AS
SELECT 
    TRIM(case_purchasing_document) AS purchasing_document_id,
    TRIM(case_item) AS item_id,
    time_timestamp AS price_change_timestamp,
    TRIM("user") AS user_id,
    TRIM(org_resource) AS org_resource,
    ROUND("cumulative_net_worth_(eur)"::numeric, 2) AS new_spend_amount_eur,
    CURRENT_TIMESTAMP AS _silver_processed_at
FROM bronze.raw_change_price
WHERE case_purchasing_document IS NOT NULL 
  AND case_item IS NOT NULL;

CREATE INDEX idx_silver_price_change_doc_item ON silver.stg_price_changes(purchasing_document_id, item_id);

COMMENT ON TABLE silver.stg_price_changes IS 
'Camada Silver: Auditoria de alterações de preços em ordens de compra emitidas.';
