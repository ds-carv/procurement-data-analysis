# Modelagem Dimensional: Camada Gold (Star Schema de Ralph Kimball)

A **Camada Gold** implementa a modelagem dimensional em Esquema Estrela (*Star Schema*), separando fatos mensuráveis e tabelas de dimensões contextuais para fornecer alta performance analítica para dashboards executivos e relatórios C-Level.

---

## 1. Diagrama Estrela (Star Schema)

```mermaid
erDiagram
    FACT_REQ_TO_PAY }|--|| DIM_SUPPLIER : "supplier_key"
    FACT_REQ_TO_PAY }|--|| DIM_COMMODITY : "commodity_key"
    FACT_REQ_TO_PAY }|--|| DIM_COMPANY : "company_key"
    FACT_REQ_TO_PAY }|--|| DIM_CALENDAR : "order_date_key"
    FACT_REQ_TO_PAY }|--|| DIM_COMPLIANCE : "compliance_key"

    DIM_SUPPLIER {
        int supplier_key PK "Chave substituta"
        string vendor_id UK "Código cadastral original"
        string supplier_name_fictional "Razão Social Fictícia"
        string fictional_tax_id "CNPJ Fictício formatado"
        string abc_classification "Curva ABC (Classe A, B, C)"
        string kraljic_category "Matriz de Kraljic (Estratégico, etc.)"
        numeric total_historical_spend_eur "Spend histórico acumulado"
    }

    DIM_COMMODITY {
        int commodity_key PK "Chave substituta"
        string macro_spend_area "Macro Família / Área (21 áreas)"
        string commodity_group "Grupo de Mercadoria (136 grupos)"
        string spend_classification_desc "Diretos vs Indiretos"
        string item_type "Standard vs Service"
    }

    DIM_COMPANY {
        int company_key PK "Chave substituta"
        string company_code UK "Código da subsidiária"
        string company_name_fictional "Planta / Unidade Fictícia"
        string fictional_city "Cidade"
        string fictional_state "Estado"
    }

    DIM_CALENDAR {
        int date_key PK "Data YYYYMMDD"
        date full_date "Data completa"
        int year "Ano"
        int quarter "Trimestre"
        int month "Mês"
        string month_name "Nome do Mês"
        string month_year "Ano-Mês"
        boolean is_weekend "Flag fim de semana"
    }

    DIM_COMPLIANCE {
        int compliance_key PK "Chave do status"
        string compliance_status "Status de governança"
        string risk_level "Nível de Risco"
        string governance_action "Ação recomendada"
    }
```

---

## 2. Resumo das Dimensões Criadas

1. **`gold.dim_supplier` (1.975 fornecedores)**:
   - Razões sociais e CNPJs 100% fictícios para preservar sigilo institucional.
   - Segmentação da **Curva ABC de Spend**:
     - *Classe A*: 219 fornecedores concentram 79,9% do spend total (€796,7 milhões).
     - *Classe B*: 413 fornecedores respondem por 15,1% do spend.
     - *Classe C (Cauda longa)*: 1.343 fornecedores pulverizam os 5% restantes.
   - **Matriz de Kraljic**: Classificação em Estratégico, Alavancagem, Gargalo e Rotineiro.
2. **`gold.dim_commodity` (243 combinações)**:
   - 21 Macro Áreas (ex: *Logistics*, *Packaging*, *Trading & End Products*, *Additives*).
   - 136 Grupos de Mercadoria (ex: *Metal Containers*, *Road Packed*, *Digital Marketing*).
   - Divisão em Compras Diretas (*PR*) e Indiretas (*NPR*).
3. **`gold.dim_company` (4 empresas)**:
   - Plantas e unidades fictícias no Brasil (São Paulo, Curitiba, Rio de Janeiro e Goiânia).
4. **`gold.dim_calendar` (1.825 dias)**:
   - Calendário contínuo de 2017 a 2021 para suportar métricas de *Time Intelligence* (MoM, YoY, YTD).
5. **`gold.dim_compliance` (4 status)**:
   - Classificação de risco e ações recomendadas de auditoria.
