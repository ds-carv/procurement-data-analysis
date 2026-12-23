-- ==============================================================================
-- Modelagem Dimensional: Camada Gold (Star Schema de Ralph Kimball)
-- Script: 04_create_gold_dimensions.sql
-- Objetivo: Criação das 5 Tabelas de Dimensão Analíticas
-- Observação: Todos os nomes, CNPJs e unidades são 100% FICTÍCIOS para portfólio.
-- ==============================================================================

-- 1. Garantir que o schema gold existe
CREATE SCHEMA IF NOT EXISTS gold;

-- ==============================================================================
-- 2. DIMENSÃO FORNECEDOR (gold.dim_supplier)
--    Enriquecida com Curva ABC de Spend, Matriz de Kraljic e Cadastro Fictício
-- ==============================================================================
DROP TABLE IF EXISTS gold.dim_supplier CASCADE;

CREATE TABLE gold.dim_supplier AS
WITH vendor_metrics AS (
    SELECT 
        vendor_id,
        COUNT(*) AS total_po_items,
        COUNT(DISTINCT purchasing_document_id) AS total_orders,
        SUM(spend_amount_eur) AS total_spend_eur,
        AVG(spend_amount_eur) AS avg_po_item_spend_eur
    FROM silver.stg_purchase_orders
    WHERE vendor_id IS NOT NULL
    GROUP BY vendor_id
),
vendor_ranked AS (
    SELECT 
        vm.*,
        SUM(total_spend_eur) OVER (ORDER BY total_spend_eur DESC) / NULLIF(SUM(total_spend_eur) OVER (), 0) AS cumulative_spend_ratio,
        ROW_NUMBER() OVER (ORDER BY total_spend_eur DESC) AS spend_rank
    FROM vendor_metrics vm
),
fictional_dictionaries AS (
    SELECT 
        ARRAY['Apex', 'Nexus', 'Vortex', 'NovaTech', 'Quantum', 'Horizonte', 'Titan', 'Stellar', 'Atlas', 'Aura', 
              'Polaris', 'Orion', 'Delta', 'Pinnacle', 'Synergy', 'Zenith', 'Prisma', 'Optima', 'Omega', 'Vanguard'] AS prefixes,
        ARRAY['Química & Polímeros', 'Embalagens & Contêineres', 'Logística & Distribuição', 'Insumos Industriais', 
              'Sistemas & Tecnologia', 'Facilities & Serviços', 'Transportes Pesados', 'Metais & Estruturas', 
              'Comércio Internacional', 'Manutenção & Peças'] AS cores,
        ARRAY['S.A.', 'Ltda.', 'do Brasil Ltda.', 'Indústria e Comércio S.A.', 'Comercial Ltda.', 'Logística Integrada S.A.'] AS suffixes
)
SELECT 
    vr.spend_rank AS supplier_key,
    vr.vendor_id,
    
    -- Geração Determinística de Razão Social 100% Fictícia
    (
        dict.prefixes[1 + mod(abs(hashtext(vr.vendor_id)), 20)] || ' ' ||
        dict.cores[1 + mod(abs(hashtext(vr.vendor_id || '_core')), 10)] || ' ' ||
        dict.suffixes[1 + mod(abs(hashtext(vr.vendor_id || '_suf')), 6)]
    )::VARCHAR(255) AS supplier_name_fictional,

    -- Geração de CNPJ Fictício formatado
    (
        '00.' || 
        lpad((100 + mod(abs(hashtext(vr.vendor_id)), 899))::text, 3, '0') || '.' ||
        lpad((100 + mod(abs(hashtext(vr.vendor_id || '_b')), 899))::text, 3, '0') || '/0001-' ||
        lpad((10 + mod(abs(hashtext(vr.vendor_id || '_c')), 89))::text, 2, '0')
    )::VARCHAR(20) AS fictional_tax_id,

    -- Segmentação Curva ABC de Spend
    CASE 
        WHEN vr.cumulative_spend_ratio <= 0.80 THEN 'Classe A (Curva ABC - 80% do Spend)'
        WHEN vr.cumulative_spend_ratio <= 0.95 THEN 'Classe B (Curva ABC - 15% do Spend)'
        ELSE 'Classe C (Curva ABC - 5% do Spend)'
    END::VARCHAR(50) AS abc_classification,

    -- Matriz de Kraljic (Segmentação Estratégica de Compras)
    CASE 
        WHEN vr.cumulative_spend_ratio <= 0.80 AND vr.total_orders >= 50 THEN 'Estratégico (Strategic)'
        WHEN vr.cumulative_spend_ratio <= 0.80 AND vr.total_orders < 50 THEN 'Alavancagem (Leverage)'
        WHEN vr.cumulative_spend_ratio > 0.80 AND vr.total_orders >= 50 THEN 'Gargalo (Bottleneck)'
        ELSE 'Rotineiro (Non-Critical)'
    END::VARCHAR(50) AS kraljic_category,

    vr.total_po_items,
    vr.total_orders,
    ROUND(vr.total_spend_eur, 2) AS total_historical_spend_eur,
    ROUND(vr.avg_po_item_spend_eur, 2) AS avg_item_spend_eur,
    ROUND((vr.cumulative_spend_ratio * 100)::numeric, 2) AS cumulative_spend_pct,
    CURRENT_TIMESTAMP AS _gold_created_at
FROM vendor_ranked vr
CROSS JOIN fictional_dictionaries dict;

ALTER TABLE gold.dim_supplier ADD PRIMARY KEY (supplier_key);
CREATE UNIQUE INDEX idx_dim_supplier_vendor_id ON gold.dim_supplier(vendor_id);
CREATE INDEX idx_dim_supplier_abc ON gold.dim_supplier(abc_classification);
CREATE INDEX idx_dim_supplier_kraljic ON gold.dim_supplier(kraljic_category);

COMMENT ON TABLE gold.dim_supplier IS 
'Camada Gold: Dimensão Fornecedor enriquecida com Curva ABC, Matriz de Kraljic e Nomes/CNPJs 100% fictícios.';

-- ==============================================================================
-- 3. DIMENSÃO GRUPO DE MERCADORIA / COMMODITY (gold.dim_commodity)
--    Mapeia as 21 Macro Áreas e 136 Sub-áreas de Compras da empresa
-- ==============================================================================
DROP TABLE IF EXISTS gold.dim_commodity CASCADE;

CREATE TABLE gold.dim_commodity AS
WITH distinct_commodities AS (
    SELECT DISTINCT 
        COALESCE(spend_area, 'Não Informado') AS macro_spend_area,
        COALESCE(sub_spend_area, 'Não Informado') AS commodity_group,
        COALESCE(spend_classification, 'Outros') AS spend_classification_code,
        CASE 
            WHEN spend_classification = 'PR' THEN 'Diretos (Product-Related)'
            WHEN spend_classification = 'NPR' THEN 'Indiretos (Non-Product Related)'
            ELSE 'Geral / Outros'
        END AS spend_classification_desc,
        COALESCE(item_type, 'Standard') AS item_type
    FROM silver.stg_purchase_orders
)
SELECT 
    ROW_NUMBER() OVER (ORDER BY macro_spend_area, commodity_group, item_type) AS commodity_key,
    macro_spend_area,
    commodity_group,
    spend_classification_code,
    spend_classification_desc,
    item_type,
    CURRENT_TIMESTAMP AS _gold_created_at
FROM distinct_commodities;

ALTER TABLE gold.dim_commodity ADD PRIMARY KEY (commodity_key);
CREATE INDEX idx_dim_commodity_macro ON gold.dim_commodity(macro_spend_area);
CREATE INDEX idx_dim_commodity_group ON gold.dim_commodity(commodity_group);
CREATE INDEX idx_dim_commodity_type ON gold.dim_commodity(spend_classification_code);

COMMENT ON TABLE gold.dim_commodity IS 
'Camada Gold: Dimensão Mercadorias contendo Macro Famílias, Grupos de Mercadoria e Compras Diretas/Indiretas.';

-- ==============================================================================
-- 4. DIMENSÃO EMPRESA / SUBSIDIÁRIA (gold.dim_company)
--    Mapeia as 4 subsidiárias corporativas com dados fictícios de plantas
-- ==============================================================================
DROP TABLE IF EXISTS gold.dim_company CASCADE;

CREATE TABLE gold.dim_company AS
SELECT 
    CASE company_code
        WHEN 'companyID_0000' THEN 1
        WHEN 'companyID_0001' THEN 2
        WHEN 'companyID_0002' THEN 3
        WHEN 'companyID_0003' THEN 4
        ELSE 99
    END AS company_key,
    company_code,
    CASE company_code
        WHEN 'companyID_0000' THEN 'Unidade Matriz - Sudeste'
        WHEN 'companyID_0001' THEN 'Complexo Industrial Sul'
        WHEN 'companyID_0002' THEN 'Centro de Distribuição Leste'
        WHEN 'companyID_0003' THEN 'Polo Operacional Centro-Oeste'
        ELSE 'Outras Unidades'
    END::VARCHAR(100) AS company_name_fictional,
    CASE company_code
        WHEN 'companyID_0000' THEN 'São Paulo'
        WHEN 'companyID_0001' THEN 'Curitiba'
        WHEN 'companyID_0002' THEN 'Rio de Janeiro'
        WHEN 'companyID_0003' THEN 'Goiânia'
        ELSE 'Brasil'
    END::VARCHAR(50) AS fictional_city,
    CASE company_code
        WHEN 'companyID_0000' THEN 'SP'
        WHEN 'companyID_0001' THEN 'PR'
        WHEN 'companyID_0002' THEN 'RJ'
        WHEN 'companyID_0003' THEN 'GO'
        ELSE 'BR'
    END::VARCHAR(10) AS fictional_state,
    CASE company_code
        WHEN 'companyID_0000' THEN '10.234.567/0001-89'
        WHEN 'companyID_0001' THEN '10.234.567/0002-60'
        WHEN 'companyID_0002' THEN '10.234.567/0003-40'
        WHEN 'companyID_0003' THEN '10.234.567/0004-21'
        ELSE '10.234.567/0099-00'
    END::VARCHAR(20) AS fictional_tax_id,
    'Brasil'::VARCHAR(50) AS country,
    CURRENT_TIMESTAMP AS _gold_created_at
FROM (SELECT DISTINCT company_code FROM silver.stg_purchase_orders WHERE company_code IS NOT NULL) sub;

ALTER TABLE gold.dim_company ADD PRIMARY KEY (company_key);
CREATE UNIQUE INDEX idx_dim_company_code ON gold.dim_company(company_code);

COMMENT ON TABLE gold.dim_company IS 
'Camada Gold: Dimensão Empresa com mapeamento das 4 subsidiárias e plantas corporativas fictícias.';

-- ==============================================================================
-- 5. DIMENSÃO CALENDÁRIO / TEMPO (gold.dim_calendar)
--    Série contínua de datas de 2017 a 2021 para suportar Time Intelligence
-- ==============================================================================
DROP TABLE IF EXISTS gold.dim_calendar CASCADE;

CREATE TABLE gold.dim_calendar AS
WITH date_series AS (
    SELECT generate_series('2017-01-01'::date, '2021-12-31'::date, '1 day'::interval)::date AS datum
)
SELECT 
    TO_CHAR(datum, 'YYYYMMDD')::INT AS date_key,
    datum AS full_date,
    EXTRACT(YEAR FROM datum)::INT AS "year",
    EXTRACT(QUARTER FROM datum)::INT AS "quarter",
    'T' || EXTRACT(QUARTER FROM datum)::TEXT AS quarter_name,
    EXTRACT(MONTH FROM datum)::INT AS "month",
    TO_CHAR(datum, 'TMMonth') AS month_name,
    TO_CHAR(datum, 'YYYY-MM') AS month_year,
    EXTRACT(DAY FROM datum)::INT AS day_of_month,
    EXTRACT(ISODOW FROM datum)::INT AS day_of_week,
    TO_CHAR(datum, 'TMDay') AS day_name,
    (EXTRACT(ISODOW FROM datum) IN (6, 7)) AS is_weekend,
    CURRENT_TIMESTAMP AS _gold_created_at
FROM date_series;

ALTER TABLE gold.dim_calendar ADD PRIMARY KEY (date_key);
CREATE UNIQUE INDEX idx_dim_calendar_date ON gold.dim_calendar(full_date);
CREATE INDEX idx_dim_calendar_year_month ON gold.dim_calendar("year", "month");

COMMENT ON TABLE gold.dim_calendar IS 
'Camada Gold: Dimensão Calendário com atributos analíticos para séries temporais e filtros de período.';

-- ==============================================================================
-- 6. DIMENSÃO CONFORMIDADE & AUDITORIA (gold.dim_compliance)
-- ==============================================================================
DROP TABLE IF EXISTS gold.dim_compliance CASCADE;

CREATE TABLE gold.dim_compliance AS
SELECT * FROM (VALUES 
    (1, 'Conforme (Processo Padrao)', 'Baixo Risco', 'Fluxo padrao aprovado sem inconformidades', 'Liberado'),
    (2, 'Maverick Spend (Sem Requisicao Previa)', 'Alto Risco', 'Pedido emitido diretamente ao fornecedor sem PR previa', 'Auditoria de Processo & Regularizacao'),
    (3, 'Preco Alterado Pos-Emissao', 'Medio Risco', 'Valor do pedido sofreu alteracao/renegociacao apos emissao', 'Validacao Financeira de Variacao'),
    (4, 'Violacao Three-Way (Fatura antes de GR)', 'Alto Risco', 'Fatura lancada sem confirmacao de entrada de mercadoria', 'Bloqueio de Pagamento Imediato')
) AS t(compliance_key, compliance_status, risk_level, risk_description, governance_action);

ALTER TABLE gold.dim_compliance ADD PRIMARY KEY (compliance_key);
CREATE UNIQUE INDEX idx_dim_compliance_status ON gold.dim_compliance(compliance_status);

COMMENT ON TABLE gold.dim_compliance IS 
'Camada Gold: Dimensão de Regras de Auditoria, Níveis de Risco e Ações de Governança.';
