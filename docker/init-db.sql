-- ==============================================================================
-- Script de Inicialização da Arquitetura Medalhão (PostgreSQL)
-- Projeto: Procurement Data Analysis (Req-to-Pay)
-- ==============================================================================

-- 1. Criação dos Schemas da Arquitetura Medalhão
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

-- 2. Documentação e Governança dos Schemas
COMMENT ON SCHEMA bronze IS 
'Camada Bronze: Armazena dados transacionais brutos (Raw) extraídos diretamente das fontes de ERP/Compras (PR, PO, GR, INV) sem alterações estruturais.';

COMMENT ON SCHEMA silver IS 
'Camada Silver: Armazena dados tratados, tipados, deduplicados e enriquecidos, com validações de conformidade de processos de compra e detecção de anomalias.';

COMMENT ON SCHEMA gold IS 
'Camada Gold: Camada analítica modelada em Star Schema (Kimball). Contém tabelas Fato e Dimensões otimizadas para consultas analíticas, relatórios executivos e dashboards.';

-- 3. Habilitação de extensões úteis para análise de dados e performance
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";
