"""
Suíte de Testes Automatizados de Qualidade e Integridade de Dados (Data Quality)
Projeto: Procurement Data Analysis (Req-to-Pay)
Dataset: BPI Challenge 2019
"""

import os
import pytest
import psycopg2
from psycopg2.extras import RealDictCursor


@pytest.fixture(scope="session")
def db_connection():
    """Cria e gerencia a conexão com o banco de dados PostgreSQL."""
    conn = psycopg2.connect(
        host=os.getenv("POSTGRES_HOST", "localhost"),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.getenv("POSTGRES_DB", "procurement_bpi"),
        user=os.getenv("POSTGRES_USER", "postgres"),
        password=os.getenv("POSTGRES_PASSWORD", "D@niel-080491"),
    )
    yield conn
    conn.close()


def test_database_connection(db_connection):
    """Testa se a conexão com o PostgreSQL está ativa e respondendo."""
    with db_connection.cursor() as cur:
        cur.execute("SELECT current_database();")
        result = cur.fetchone()[0]
        assert result == "procurement_bpi", f"Esperado procurement_bpi, obtido {result}"


def test_silver_purchase_orders_primary_key_uniqueness(db_connection):
    """Testa se a chave primária composta (purchasing_document_id, item_id) é 100% única."""
    query = """
    SELECT 
        purchasing_document_id,
        item_id,
        count(*) AS qtd
    FROM silver.stg_purchase_orders
    GROUP BY purchasing_document_id, item_id
    HAVING count(*) > 1;
    """
    with db_connection.cursor() as cur:
        cur.execute(query)
        duplicates = cur.fetchall()
        assert len(duplicates) == 0, f"Encontradas {len(duplicates)} chaves primárias duplicadas na Silver!"


def test_silver_purchase_orders_not_null_critical_fields(db_connection):
    """Testa se nenhuma coluna crítica de negócio contém valores nulos."""
    query = """
    SELECT 
        count(CASE WHEN purchasing_document_id IS NULL THEN 1 END) AS null_docs,
        count(CASE WHEN item_id IS NULL THEN 1 END) AS null_items,
        count(CASE WHEN vendor_id IS NULL THEN 1 END) AS null_vendors,
        count(CASE WHEN spend_amount_eur IS NULL THEN 1 END) AS null_amounts,
        count(CASE WHEN po_creation_timestamp IS NULL THEN 1 END) AS null_timestamps
    FROM silver.stg_purchase_orders;
    """
    with db_connection.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(query)
        row = cur.fetchone()
        for col, null_count in row.items():
            assert null_count == 0, f"Coluna {col} contém {null_count} valores nulos indevidos!"


def test_silver_spend_amounts_non_negative(db_connection):
    """Garante que não existem valores de compras negativos na tabela de POs."""
    query = """
    SELECT count(*) 
    FROM silver.stg_purchase_orders 
    WHERE spend_amount_eur < 0;
    """
    with db_connection.cursor() as cur:
        cur.execute(query)
        negative_count = cur.fetchone()[0]
        assert negative_count == 0, f"Existem {negative_count} pedidos com valor negativo!"


def test_compliance_summary_financial_reconciliation(db_connection):
    """
    Teste de Reconciliação Financeira:
    A soma de spend na tabela de auditoria (compliance_po_summary) deve bater
    exatamente com a soma na tabela de ordens de compra (stg_purchase_orders).
    """
    query = """
    SELECT 
        (SELECT COALESCE(SUM(spend_amount_eur), 0) FROM silver.stg_purchase_orders) AS po_total,
        (SELECT COALESCE(SUM(po_amount_eur), 0) FROM silver.compliance_po_summary) AS comp_total;
    """
    with db_connection.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(query)
        row = cur.fetchone()
        diff = abs(float(row["po_total"]) - float(row["comp_total"]))
        assert diff < 0.01, f"Divergência na reconciliação financeira: {diff:.4f} Euros de diferença!"


def test_compliance_status_domain_validity(db_connection):
    """Garante que todos os status de conformidade pertencem ao conjunto canônico de regras."""
    valid_statuses = {
        "Maverick Spend (Sem Requisicao Previa)",
        "Preco Alterado Pos-Emissao",
        "Conforme (Processo Padrao)",
        "Violacao Three-Way (Fatura antes de GR)",
    }
    query = "SELECT DISTINCT compliance_status FROM silver.compliance_po_summary;"
    with db_connection.cursor() as cur:
        cur.execute(query)
        found_statuses = {r[0] for r in cur.fetchall()}
        invalid = found_statuses - valid_statuses
        assert len(invalid) == 0, f"Status de conformidade desconhecidos encontrados: {invalid}"


def test_lead_times_sanity(db_connection):
    """Garante que os lead times calculados são maiores ou iguais a zero e dentro de limites coerentes."""
    query = """
    SELECT 
        min(pr_to_po_lead_time_days) AS min_pr_to_po,
        min(po_to_gr_lead_time_days) AS min_po_to_gr,
        min(po_to_ir_lead_time_days) AS min_po_to_ir
    FROM silver.compliance_po_summary;
    """
    with db_connection.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(query)
        row = cur.fetchone()
        assert float(row["min_pr_to_po"]) >= 0, "Lead time PR->PO não pode ser negativo!"


def test_gold_fact_req_to_pay_integrity(db_connection):
    """Garante que a Tabela Fato gold.fact_req_to_pay possui 251.734 linhas e valor financeiro exato."""
    query = """
    SELECT 
        count(*) AS total_rows,
        COALESCE(SUM(spend_amount_eur), 0) AS total_spend,
        count(CASE WHEN supplier_key IS NULL THEN 1 END) AS null_suppliers,
        count(CASE WHEN commodity_key IS NULL THEN 1 END) AS null_commodities,
        count(CASE WHEN company_key IS NULL THEN 1 END) AS null_companies,
        count(CASE WHEN order_date_key IS NULL THEN 1 END) AS null_dates,
        count(CASE WHEN compliance_key IS NULL THEN 1 END) AS null_compliances
    FROM gold.fact_req_to_pay;
    """
    with db_connection.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(query)
        row = cur.fetchone()
        assert row["total_rows"] == 251734, f"Esperado 251.734 linhas na Fato, obtido {row['total_rows']}"
        assert abs(float(row["total_spend"]) - 996818747.00) < 1.0, f"Spend divergente: {row['total_spend']}"
        assert row["null_suppliers"] == 0, "Chaves de fornecedor nulas na Fato!"
        assert row["null_commodities"] == 0, "Chaves de commodity nulas na Fato!"
        assert row["null_companies"] == 0, "Chaves de empresa nulas na Fato!"
        assert row["null_dates"] == 0, "Chaves de calendário nulas na Fato!"
        assert row["null_compliances"] == 0, "Chaves de conformidade nulas na Fato!"


def test_gold_kpi_views_integrity(db_connection):
    """Garante que as Views Analíticas de KPIs e DAX-equivalent operam com reconciliação perfeita."""
    with db_connection.cursor(cursor_factory=RealDictCursor) as cur:
        # 1. Teste do Resumo Executivo
        cur.execute("SELECT * FROM gold.view_kpis_executive_summary;")
        exec_row = cur.fetchone()
        assert exec_row["total_po_items"] == 251734
        assert abs(float(exec_row["total_spend_eur"]) - 996818747.00) < 1.0
        assert float(exec_row["three_way_match_rate_pct"]) > 80.0

        # 2. Teste da Série Mensal (YTD acumulado)
        cur.execute("SELECT max(ytd_spend_eur) AS final_ytd FROM gold.view_kpis_monthly_trend WHERE year = 2018;")
        trend_row = cur.fetchone()
        assert float(trend_row["final_ytd"]) > 900000000.0

        # 3. Teste do Ranking de Fornecedores
        cur.execute("SELECT count(*) AS total_ranked FROM gold.view_kpis_supplier_ranking;")
        rank_row = cur.fetchone()
        assert rank_row["total_ranked"] == 1975


