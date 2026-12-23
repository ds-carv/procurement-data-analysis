# Dicionário de Dados: Camada Silver (Cleansed & Conformed)

A **Camada Silver** armazena dados que passaram por limpeza, enriquecimento, remoção de caracteres especiais em nomes de colunas, tipificação rigorosa de dados monetários (`NUMERIC(15, 2)`) e de datas (`TIMESTAMPTZ`), servindo de base sólida para a modelagem dimensional da Camada Gold.

---

## 1. Tabela: `silver.stg_purchase_orders`
Representa os itens individuais das Ordens de Compra (PO Line Items) emitidas pela organização.

- **Chave Primária Composta**: `(purchasing_document_id, item_id)`
- **Volume**: 251.734 registros

| Nome da Coluna | Tipo de Dado | Descrição de Negócio |
| :--- | :--- | :--- |
| `purchasing_document_id` | `VARCHAR(50)` | Número oficial do pedido de compra no ERP (EBELN no SAP). |
| `item_id` | `VARCHAR(50)` | Número sequencial da linha/item dentro do pedido (EBELP). |
| `vendor_id` | `VARCHAR(50)` | Identificador cadastral do fornecedor contratado. |
| `company_code` | `VARCHAR(50)` | Código da empresa / subsidiária adquirente. |
| `spend_area` | `VARCHAR(100)` | Macroárea corporativa de gastos (ex: Operational, Facilities). |
| `sub_spend_area` | `VARCHAR(100)` | Subcategoria orçamentária do gasto. |
| `spend_classification` | `VARCHAR(100)` | Classificação de compras (Diretos, Indiretos, Serviços). |
| `document_type` | `VARCHAR(50)` | Tipo de documento no ERP (Standard PO, Framework, etc.). |
| `doc_category_name` | `VARCHAR(100)` | Categoria do documento de compras. |
| `item_type` | `VARCHAR(50)` | Tipo de material ou serviço contratado. |
| `item_category` | `VARCHAR(100)` | Categoria de suprimentos do item. |
| `spend_amount_eur` | `NUMERIC(15, 2)` | Valor financeiro líquido do item do pedido em Euros. |
| `po_creation_timestamp` | `TIMESTAMPTZ` | Carimbo de data e hora de emissão da PO ao fornecedor. |
| `is_gr_based_invoice_verification` | `BOOLEAN` | Flag indicativa se a fatura exige conferência de entrega (*Three-Way Match*). |
| `is_goods_receipt_required` | `BOOLEAN` | Flag indicando se há exigência formal de entrada física no armazém. |
| `source_system` | `VARCHAR(50)` | Sistema de origem dos dados no ecossistema ERP. |
| `user_id` | `VARCHAR(100)` | Usuário responsável pela criação da PO. |
| `org_resource` | `VARCHAR(100)` | Recurso operacional ou setor associado. |
| `_silver_processed_at` | `TIMESTAMPTZ` | Timestamp de processamento e carga na camada Silver. |

---

## 2. Demais Tabelas Padronizadas da Camada Silver

### `silver.stg_purchase_requisitions` (46.592 registros)
- `purchasing_document_id`, `item_id`: Chaves de amarração com a PO.
- `pr_creation_timestamp`: Data/hora em que a requisição de compra foi gerada pela área de negócio.
- `pr_estimated_amount_eur`: Valor orçado/estimado inicialmente.

### `silver.stg_goods_receipts` (314.097 registros)
- `purchasing_document_id`, `item_id`: Chaves de amarração com a PO.
- `gr_receipt_timestamp`: Data/hora real em que o material entrou no armazém (MIGO).
- `gr_amount_eur`: Valor correspondente à entrada física.

### `silver.stg_invoice_receipts` (228.760 registros)
- `purchasing_document_id`, `item_id`: Chaves de amarração com a PO.
- `ir_receipt_timestamp`: Data/hora de registro fiscal da nota no Contas a Pagar (MIRO).
- `ir_invoice_amount_eur`: Valor faturado pelo fornecedor.

### `silver.stg_invoice_clearings` (194.393 registros)
- `purchasing_document_id`, `item_id`: Chaves de amarração com a PO.
- `clearing_payment_timestamp`: Data/hora em que a fatura foi quitada/compensada no financeiro.
- `paid_amount_eur`: Valor efetivamente pago ao fornecedor.

### `silver.stg_price_changes` (12.423 registros)
- `purchasing_document_id`, `item_id`: Chaves de amarração com a PO.
- `price_change_timestamp`: Momento em que houve renegociação ou alteração de preço pós-emissão.
- `new_spend_amount_eur`: Novo valor acordado.
