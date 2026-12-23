<div align="center">

# 📦 Procurement Data Analysis (Req-to-Pay)
### Engenharia e Análise de Dados de Ponta a Ponta para Inteligência em Compras e Suprimentos

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Python](https://img.shields.io/badge/Python-3.11+-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-336791?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Docker](https://img.shields.io/badge/Docker-Enabled-2496ED?logo=docker&logoColor=white)](https://www.docker.com/)
[![Architecture](https://img.shields.io/badge/Architecture-Medallion-orange.svg)](#arquitetura-da-solução)
[![LinkedIn Series](https://img.shields.io/badge/LinkedIn-20%20Posts%20Series-0077B5?logo=linkedin&logoColor=white)](#jornada-build-in-public-no-linkedin)

</div>

---

## 🎯 Contexto e Desafio de Negócio

Em grandes organizações, o processo de **Req-to-Pay** (da Requisição de Compra ao Pagamento da Fatura) é o coração financeiro e operacional da cadeia de suprimentos. No entanto, a falta de visibilidade entre as etapas transacionais gera problemas críticos:

- **Compras Maverick (Fora de Contrato)**: Compras realizadas sem negociação prévia, gerando perdas orçamentárias expressivas.
- **Lead Time Oculto**: Ineficiência e gargalos nas etapas de aprovação de requisição, emissão do pedido e entrega pelo fornecedor.
- **Divergências de Three-Way Matching**: Conflitos entre Ordem de Compra (`PO`), Recebimento (`GR`) e Fatura Fiscal (`INV`).
- **Dependência de Ferramentas Proprietárias**: Falta de relatórios executivos rápidos e dashboards interativos leves, independentes de licenças caras.

Este projeto foi concebido para resolver esses gargalos corporativos por meio de uma **arquitetura de dados moderna, resiliente e orientada a métricas de decisão**.

---

## 🏛️ Arquitetura da Solução

O pipeline é construído seguindo os padrões de engenharia de dados com a **Arquitetura Medalhão** no PostgreSQL:

```mermaid
graph TD
    subgraph Ingestão ["1. Ingestão"]
        ERP["Dados Transacionais (ERP / Req-to-Pay)"] --> Bronze["Camada Bronze (Raw Data)"]
    end

    subgraph Refinamento ["2. Refinamento"]
        Bronze --> Silver["Camada Silver (Cleansed / Conformada)"]
        Silver -. Validações e Qualidade .-> Tests["Data Quality Tests (Pytest)"]
    end

    subgraph Modelagem ["3. Modelagem Analítica"]
        Silver --> Gold["Camada Gold (Star Schema Kimball)"]
        Gold --> Fact["fact_req_to_pay"]
        Gold --> Dims["dim_supplier | dim_item | dim_calendar | dim_cost_center"]
    end

    subgraph Entrega ["4. Camada de Consumo"]
        Gold --> ExecReport["Report Executivo Semanal (HTML/CSS)"]
        Gold --> Dashboard["Dashboard Interativo 3 Páginas (HTML/CSS/JS)"]
        ExecReport --> EmailAutomation["Disparo Automatizado por E-mail"]
    end
```

---

## 🗂️ Estrutura de Diretórios

```text
procurement-data-analysis/
├── .github/workflows/         # Pipelines de CI/CD para validação e testes
├── data/
│   ├── raw/                   # Dados brutos simulados de ERP
│   └── processed/             # Amostras tratadas
├── docker/                    # Docker Compose e DDL inicial do PostgreSQL
├── docs/                      # Diagramas, dicionário de dados e fórmulas de KPIs
├── src/
│   ├── ingestion/             # Scripts de ingestão para a Camada Bronze
│   ├── transformation/        # Pipeline de limpeza e conformidade (Camada Silver)
│   ├── modeling/              # Modelagem dimensional e criação de Fatos/Dimensões (Camada Gold)
│   ├── reporting/             # Geração do relatório executivo e rotina de e-mail
│   └── dashboard/             # Dashboard interativo com 3 páginas (Estratégico, Tático e Operacional)
├── tests/                     # Testes automatizados de qualidade e métricas
├── .env.example               # Template de variáveis de ambiente
├── .gitignore                 # Arquivos ignorados no repositório
├── requirements.txt           # Dependências do projeto
└── README.md                  # Vitrine do projeto
```

---

## 🚀 Jornada "Build in Public" no LinkedIn

Este projeto foi inteiramente estruturado e documentado em uma série de 20 entregas e publicações técnicas no LinkedIn:

| # | Marco de Entrega Técnica | Artigo / Post no LinkedIn |
| :-: | :--- | :--- |
| **01** | Setup do Repositório, Governança e Arquitetura | [O Ciclo Req-to-Pay e Dores de Compras](#) |
| **02** | Provisionamento com Docker & PostgreSQL | Infraestrutura como Código para Analytics |
| **03** | Modelagem Conceitual de Dados de Compras | Arquitetura de Dados para Procurement |
| **04** | Ingestão Transacional na Camada Bronze | Estratégias de Ingestão de Dados ERP |
| **05** | Camada Silver: Dicionário e Normalização | Arquitetura Medalhão na Prática |
| **06** | Limpeza de Dados e Validação de Tipos | Data Cleaning em Supply Chain |
| **07** | Detecção de Compras Maverick e Fraudes | Governança de Compras com SQL |
| **08** | Testes de Dados Automatizados com Pytest | Data Quality Preventivo |
| **09** | Modelagem Dimensional Star Schema (Kimball) | Modelagem Dimensional em Compras |
| **10** | Construção das Dimensões Analíticas | Dimensões e Granularidade em Procurement |
| **11** | Construção da Fato Consolidada Req-to-Pay | Centralizando o Ciclo de Vida do Pedido |
| **12** | KPIs Financeiros: Spend Analysis e Savings | Métricas que o C-Level cobra em Compras |
| **13** | KPIs Operacionais: Lead Time, OTIF e SLAs | Eficiência Operacional em Suprimentos |
| **14** | Tradução de Medidas DAX em SQL Puro | DAX vs. SQL para Medidas Dimensionais |
| **15** | Design System e UI/UX de Dashboards | UI/UX para Tomada de Decisão |
| **16** | Report Executivo Semanal em HTML5/CSS3 | Relatórios Executivos Leves e Elegantes |
| **17** | Dashboard - Página 1: Visão Estratégica Interativa | Dashboard Estratégico com Filtros Dinâmicos |
| **18** | Dashboard - Páginas 2 e 3: Tático e Operacional | Mergulho Tático e Operacional em Suprimentos |
| **19** | Automação de Disparo de E-mails com Alertas | Automação de BI e Alertas Executivos |
| **20** | CI/CD no GitHub Actions e Conclusão do Case | Portfólio Concluído: Engenharia de Ponta a Ponta |

---

## ⚡ Como Executar Localmente

### Pré-requisitos
- Docker & Docker Compose
- Python 3.11+
- Git

### Instruções

```bash
# 1. Clonar o repositório
git clone https://github.com/seu-usuario/procurement-data-analysis.git
cd procurement-data-analysis

# 2. Configurar variáveis de ambiente
cp .env.example .env

# 3. Criar ambiente virtual Python e instalar dependências
python -m venv .venv
# No Windows:
.venv\Scripts\activate
# No Linux/Mac:
source .venv/bin/activate
pip install -r requirements.txt
```

---

## 📄 Licença
Distribuído sob a licença MIT. Veja `LICENSE` para mais informações.
