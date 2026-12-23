-- ==============================================================================
-- DDL da Camada Bronze (Raw Ingestion)
-- Projeto: Procurement Data Analysis (Req-to-Pay)
-- ==============================================================================

-- 1. Tabela: Requisições de Compra (PR - Purchase Requisitions)
CREATE TABLE IF NOT EXISTS bronze.raw_purchase_requisitions (
    requisition_id VARCHAR(50) PRIMARY KEY,
    requester_id VARCHAR(100) NOT NULL,
    requester_name VARCHAR(255),
    cost_center_code VARCHAR(50) NOT NULL,
    department VARCHAR(100),
    item_code VARCHAR(50) NOT NULL,
    item_description TEXT NOT NULL,
    category VARCHAR(100) NOT NULL,
    requested_quantity NUMERIC(14, 4) NOT NULL,
    unit_of_measure VARCHAR(20) DEFAULT 'UN',
    estimated_unit_price NUMERIC(14, 2) NOT NULL,
    estimated_total_price NUMERIC(14, 2) NOT NULL,
    created_date TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    approval_date TIMESTAMP WITHOUT TIME ZONE,
    status VARCHAR(50) NOT NULL,
    -- Campos de Auditoria e Linhagem de Dados
    _ingested_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    _source_system VARCHAR(50) DEFAULT 'ERP_PROCUREMENT'
);

COMMENT ON TABLE bronze.raw_purchase_requisitions IS 
'Camada Bronze: Registros brutos das Requisições de Compras abertas por áreas de negócio.';

-- 2. Tabela: Ordens de Compra (PO - Purchase Orders)
CREATE TABLE IF NOT EXISTS bronze.raw_purchase_orders (
    po_id VARCHAR(50) PRIMARY KEY,
    requisition_id VARCHAR(50),
    supplier_id VARCHAR(50) NOT NULL,
    supplier_name VARCHAR(255) NOT NULL,
    supplier_tax_id VARCHAR(50),
    supplier_city VARCHAR(100),
    supplier_state VARCHAR(50),
    po_creation_date TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    promised_delivery_date TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    ordered_quantity NUMERIC(14, 4) NOT NULL,
    agreed_unit_price NUMERIC(14, 2) NOT NULL,
    total_amount NUMERIC(14, 2) NOT NULL,
    currency VARCHAR(10) DEFAULT 'BRL',
    payment_terms VARCHAR(50) DEFAULT 'Net 30',
    contract_id VARCHAR(50),
    has_contract BOOLEAN DEFAULT FALSE,
    buyer_name VARCHAR(100),
    status VARCHAR(50) NOT NULL,
    -- Campos de Auditoria e Linhagem de Dados
    _ingested_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    _source_system VARCHAR(50) DEFAULT 'ERP_PROCUREMENT'
);

COMMENT ON TABLE bronze.raw_purchase_orders IS 
'Camada Bronze: Ordens de Compra oficiais emitidas pelo time de Procurement aos fornecedores.';

-- 3. Tabela: Recebimento de Mercadorias (GR - Goods Receipts)
CREATE TABLE IF NOT EXISTS bronze.raw_goods_receipts (
    gr_id VARCHAR(50) PRIMARY KEY,
    po_id VARCHAR(50) NOT NULL,
    actual_delivery_date TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    quantity_received NUMERIC(14, 4) NOT NULL,
    quantity_accepted NUMERIC(14, 4) NOT NULL,
    quantity_rejected NUMERIC(14, 4) DEFAULT 0,
    warehouse_code VARCHAR(50) NOT NULL,
    received_by VARCHAR(100),
    inspection_status VARCHAR(50) NOT NULL,
    rejection_reason TEXT,
    -- Campos de Auditoria e Linhagem de Dados
    _ingested_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    _source_system VARCHAR(50) DEFAULT 'ERP_WMS'
);

COMMENT ON TABLE bronze.raw_goods_receipts IS 
'Camada Bronze: Registros físicos e fiscais de entrada de mercadorias no almoxarifado/armazém.';

-- 4. Tabela: Faturas e Contas a Pagar (INV - Invoices & Payments)
CREATE TABLE IF NOT EXISTS bronze.raw_invoices (
    invoice_id VARCHAR(50) PRIMARY KEY,
    po_id VARCHAR(50) NOT NULL,
    fiscal_invoice_number VARCHAR(100) NOT NULL,
    invoice_issue_date TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    due_date TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    payment_date TIMESTAMP WITHOUT TIME ZONE,
    invoice_amount NUMERIC(14, 2) NOT NULL,
    paid_amount NUMERIC(14, 2),
    discount_amount NUMERIC(14, 2) DEFAULT 0,
    penalty_amount NUMERIC(14, 2) DEFAULT 0,
    payment_status VARCHAR(50) NOT NULL,
    bank_account_code VARCHAR(50),
    -- Campos de Auditoria e Linhagem de Dados
    _ingested_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    _source_system VARCHAR(50) DEFAULT 'ERP_FINANCE'
);

COMMENT ON TABLE bronze.raw_invoices IS 
'Camada Bronze: Faturas fiscais e status de liquidação financeira de pagamentos.';
