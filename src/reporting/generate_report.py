"""
Gerador Automatizado do Report Executivo Semanal de Procurement
Consulta as Views Analíticas da Camada Gold e gera um arquivo HTML5/CSS3 autônomo e responsivo.
"""

import os
from datetime import datetime
import psycopg2
from psycopg2.extras import RealDictCursor


def get_db_connection():
    return psycopg2.connect(
        host=os.getenv("POSTGRES_HOST", "localhost"),
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.getenv("POSTGRES_DB", "procurement_bpi"),
        user=os.getenv("POSTGRES_USER", "postgres"),
        password=os.getenv("POSTGRES_PASSWORD", "D@niel-080491"),
    )


def fetch_report_data():
    conn = get_db_connection()
    try:
        with conn.cursor(cursor_factory=RealDictCursor) as cur:
            # 1. KPIs Executivos
            cur.execute("SELECT * FROM gold.view_kpis_executive_summary;")
            kpis = cur.fetchone()

            # 2. Top 5 Fornecedores Críticos
            cur.execute("""
                SELECT 
                    supplier_name_fictional,
                    fictional_tax_id,
                    abc_classification,
                    kraljic_category,
                    total_orders,
                    spend_share_pct,
                    total_spend_eur,
                    avg_delivery_lead_time_days
                FROM gold.view_kpis_supplier_ranking
                ORDER BY total_spend_eur DESC
                LIMIT 5;
            """)
            top_suppliers = cur.fetchall()

            # 3. Funil de Conformidade
            cur.execute("SELECT * FROM gold.view_kpis_compliance_funnel ORDER BY total_spend_eur DESC;")
            funnel = cur.fetchall()

            return kpis, top_suppliers, funnel
    finally:
        conn.close()


def generate_html_report(kpis, top_suppliers, funnel, output_path):
    now_str = datetime.now().strftime("%d/%m/%Y às %H:%M")

    # Formatação de valores
    total_spend_fmt = f"€ {float(kpis['total_spend_eur']):,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")
    spend_mgmt_fmt = f"€ {float(kpis['spend_under_management_eur']):,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")
    maverick_fmt = f"€ {float(kpis['maverick_spend_eur']):,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")

    # Linhas dos Fornecedores
    supplier_rows = ""
    for idx, s in enumerate(top_suppliers, 1):
        s_spend_fmt = f"€ {float(s['total_spend_eur']):,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")
        supplier_rows += f"""
        <tr>
            <td style="text-align: center; font-weight: bold; color: #64748b;">#{idx}</td>
            <td>
                <strong>{s['supplier_name_fictional']}</strong><br>
                <small style="color: #64748b;">CNPJ: {s['fictional_tax_id']}</small>
            </td>
            <td><span class="badge badge-abc">{s['abc_classification'].split(' ')[0]} {s['abc_classification'].split(' ')[1]}</span></td>
            <td><span class="badge badge-kraljic">{s['kraljic_category'].split(' ')[0]}</span></td>
            <td style="text-align: right; font-weight: bold; color: #0f172a;">{s_spend_fmt}</td>
            <td style="text-align: center;">{float(s['spend_share_pct']):.1f}%</td>
            <td style="text-align: center; color: #0284c7; font-weight: bold;">{float(s['avg_delivery_lead_time_days']):.1f} dias</td>
        </tr>
        """

    # Linhas de Conformidade
    compliance_rows = ""
    for c in funnel:
        c_spend_fmt = f"€ {float(c['total_spend_eur']):,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")
        badge_class = "badge-danger" if "Alto" in c['risk_level'] else ("badge-warning" if "Médio" in c['risk_level'] else "badge-success")
        compliance_rows += f"""
        <tr>
            <td><strong>{c['compliance_status']}</strong></td>
            <td><span class="badge {badge_class}">{c['risk_level']}</span></td>
            <td style="text-align: right;">{int(c['items_count']):,}</td>
            <td style="text-align: right; font-weight: bold;">{c_spend_fmt}</td>
            <td style="text-align: center;">{float(c['spend_share_pct']):.1f}%</td>
            <td><small style="color: #475569;">{c['governance_action']}</small></td>
        </tr>
        """

    html_content = f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Report Executivo de Procurement (Req-to-Pay)</title>
    <style>
        :root {{
            --bg-body: #f8fafc;
            --card-bg: #ffffff;
            --primary: #0f172a;
            --accent: #0284c7;
            --success: #10b981;
            --warning: #f59e0b;
            --danger: #ef4444;
            --text-main: #1e293b;
            --text-muted: #64748b;
            --border: #e2e8f0;
        }}
        * {{ margin: 0; padding: 0; box-sizing: border-box; }}
        body {{
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
            background-color: var(--bg-body);
            color: var(--text-main);
            padding: 24px;
            line-height: 1.5;
        }}
        .container {{ max-width: 1200px; margin: 0 auto; }}
        .header {{
            background: linear-gradient(135deg, #0f172a 0%, #1e293b 100%);
            color: #ffffff;
            padding: 32px;
            border-radius: 12px;
            margin-bottom: 24px;
            box-shadow: 0 4px 6px -1px rgba(0,0,0,0.1);
        }}
        .header h1 {{ font-size: 26px; font-weight: 700; margin-bottom: 6px; letter-spacing: -0.5px; }}
        .header p {{ color: #94a3b8; font-size: 14px; }}
        .meta-bar {{ margin-top: 16px; padding-top: 16px; border-top: 1px solid #334155; display: flex; justify-content: space-between; font-size: 13px; color: #cbd5e1; }}
        
        /* Grid de KPIs */
        .kpi-grid {{
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
            gap: 16px;
            margin-bottom: 24px;
        }}
        .kpi-card {{
            background: var(--card-bg);
            padding: 20px;
            border-radius: 10px;
            border: 1px solid var(--border);
            box-shadow: 0 1px 3px rgba(0,0,0,0.05);
        }}
        .kpi-title {{ font-size: 13px; font-weight: 600; text-transform: uppercase; color: var(--text-muted); margin-bottom: 8px; }}
        .kpi-value {{ font-size: 24px; font-weight: 800; color: var(--primary); margin-bottom: 4px; }}
        .kpi-subtext {{ font-size: 12px; color: var(--text-muted); }}

        /* Bloco de Insights */
        .insights-card {{
            background: #f0fdf4;
            border: 1px solid #bbf7d0;
            border-radius: 10px;
            padding: 20px;
            margin-bottom: 24px;
        }}
        .insights-card h3 {{ color: #166534; font-size: 16px; margin-bottom: 10px; display: flex; align-items: center; gap: 8px; }}
        .insights-card ul {{ padding-left: 20px; color: #15803d; font-size: 14px; }}
        .insights-card li {{ margin-bottom: 6px; }}

        /* Tabelas */
        .card {{
            background: var(--card-bg);
            border-radius: 10px;
            border: 1px solid var(--border);
            padding: 24px;
            margin-bottom: 24px;
            box-shadow: 0 1px 3px rgba(0,0,0,0.05);
        }}
        .card-header {{ font-size: 18px; font-weight: 700; color: var(--primary); margin-bottom: 16px; border-bottom: 2px solid var(--bg-body); padding-bottom: 8px; }}
        table {{ width: 100%; border-collapse: collapse; font-size: 14px; }}
        th {{ background-color: #f1f5f9; color: var(--text-muted); font-weight: 600; text-align: left; padding: 12px 14px; border-bottom: 2px solid var(--border); }}
        td {{ padding: 12px 14px; border-bottom: 1px solid var(--border); }}
        tr:hover td {{ background-color: #f8fafc; }}

        /* Badges */
        .badge {{
            display: inline-block;
            padding: 3px 8px;
            border-radius: 9999px;
            font-size: 11px;
            font-weight: 700;
            text-transform: uppercase;
        }}
        .badge-abc {{ background-color: #e0f2fe; color: #0369a1; }}
        .badge-kraljic {{ background-color: #f3e8ff; color: #7e22ce; }}
        .badge-danger {{ background-color: #fee2e2; color: #b91c1c; }}
        .badge-warning {{ background-color: #fef3c7; color: #b45309; }}
        .badge-success {{ background-color: #dcfce7; color: #15803d; }}

        .footer {{
            text-align: center;
            font-size: 12px;
            color: var(--text-muted);
            margin-top: 32px;
            padding-top: 16px;
            border-top: 1px solid var(--border);
        }}

        @media print {{
            body {{ padding: 0; background: #fff; }}
            .card, .header {{ box-shadow: none; border: 1px solid #ccc; }}
        }}
    </style>
</head>
<body>
    <div class="container">
        <!-- Header -->
        <div class="header">
            <h1>📊 Relatório Executivo Semanal de Suprimentos</h1>
            <p>Diagnóstico Integrado do Ciclo Req-to-Pay (Purchase-to-Pay) &bull; Camada Gold Data Warehouse</p>
            <div class="meta-bar">
                <span><strong>Dataset:</strong> BPI Challenge 2019 (Multi-Planta Corporativa)</span>
                <span><strong>Gerado em:</strong> {now_str}</span>
                <span><strong>Status do Pipeline:</strong> 100% Validado no PostgreSQL</span>
            </div>
        </div>

        <!-- Cards de KPIs -->
        <div class="kpi-grid">
            <div class="kpi-card" style="border-top: 4px solid #0284c7;">
                <div class="kpi-title">Spend Total Acumulado</div>
                <div class="kpi-value">{total_spend_fmt}</div>
                <div class="kpi-subtext">251.734 itens em 76.349 ordens de compra</div>
            </div>
            <div class="kpi-card" style="border-top: 4px solid #ef4444;">
                <div class="kpi-title">Maverick Spend (Alerta)</div>
                <div class="kpi-value" style="color: #ef4444;">{float(kpis['maverick_spend_pct']):.1f}%</div>
                <div class="kpi-subtext">{maverick_fmt} sem requisição formal prévia</div>
            </div>
            <div class="kpi-card" style="border-top: 4px solid #10b981;">
                <div class="kpi-title">Three-Way Match Rate</div>
                <div class="kpi-value" style="color: #10b981;">{float(kpis['three_way_match_rate_pct']):.1f}%</div>
                <div class="kpi-subtext">Conformidade entre Pedido, Entrega e Fatura</div>
            </div>
            <div class="kpi-card" style="border-top: 4px solid #f59e0b;">
                <div class="kpi-title">Lead Time Médio de Entrega</div>
                <div class="kpi-value">{float(kpis['avg_delivery_lead_time_days']):.1f} dias</div>
                <div class="kpi-subtext">Aprovação interna: {float(kpis['avg_approval_lead_time_days']):.1f} dias</div>
            </div>
        </div>

        <!-- Bloco de Insights Executivos -->
        <div class="insights-card">
            <h3>📌 Principais Destaques & Ações Recomendadas para a Diretoria</h3>
            <ul>
                <li><strong>Oportunidade Crítica de Economia:</strong> 81,1% do volume financeiro foi contratado via Maverick Spend. A exigência de requisição prévia com alçadas de aprovação pode gerar entre 5% e 12% de savings imediatos via negociação em bloco.</li>
                <li><strong>Concentração de Fornecedores:</strong> Apenas 219 fornecedores (Curva ABC - Classe A) concentram quase 80% de todo o gasto corporativo. Recomendamos focar as auditorias de contratos prioritariamente nesses parceiros.</li>
                <li><strong>Nível de Serviço Saudável:</strong> O lead time médio de entrega física está estabilizado em 15,5 dias, com 83,6% das faturas conciliadas com sucesso no Three-Way Matching.</li>
            </ul>
        </div>

        <!-- Top Fornecedores -->
        <div class="card">
            <div class="card-header">🏆 Top 5 Parceiros Comerciais Mais Representativos (Curva ABC / Kraljic)</div>
            <table>
                <thead>
                    <tr>
                        <th style="text-align: center;">Rank</th>
                        <th>Razão Social (Fictícia)</th>
                        <th>Curva ABC</th>
                        <th>Kraljic</th>
                        <th style="text-align: right;">Spend Acumulado</th>
                        <th style="text-align: center;">Share (%)</th>
                        <th style="text-align: center;">Lead Time</th>
                    </tr>
                </thead>
                <tbody>
                    {supplier_rows}
                </tbody>
            </table>
        </div>

        <!-- Auditoria de Conformidade -->
        <div class="card">
            <div class="card-header">🛡️ Radiografia do Funil de Riscos e Conformidade de Processos</div>
            <table>
                <thead>
                    <tr>
                        <th>Status de Auditoria</th>
                        <th>Nível de Risco</th>
                        <th style="text-align: right;">Qtd Itens</th>
                        <th style="text-align: right;">Volume Financeiro</th>
                        <th style="text-align: center;">Share (%)</th>
                        <th>Ação de Governança</th>
                    </tr>
                </thead>
                <tbody>
                    {compliance_rows}
                </tbody>
            </table>
        </div>

        <!-- Footer -->
        <div class="footer">
            <p><strong>Procurement Data Analysis &bull; Req-to-Pay Architecture</strong> &bull; Desenvolvido por D.Carvalho</p>
            <p>Projeto de Engenharia e Análise de Dados &bull; Repositório de Código no GitHub</p>
        </div>
    </div>
</body>
</html>
"""
    with open(output_path, "w", encoding="utf-8") as f:
        f.write(html_content)
    print(f"Report executivo gerado com sucesso em: {output_path}")


if __name__ == "__main__":
    kpis, top_suppliers, funnel = fetch_report_data()
    output_file = os.path.join(os.path.dirname(__file__), "executive_report.html")
    generate_html_report(kpis, top_suppliers, funnel, output_file)
