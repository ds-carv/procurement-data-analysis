# Modelo Conceitual e Arquitetura de Dados: BPI Challenge 2019 (Req-to-Pay)

Este documento estabelece o modelo conceitual de engenharia e análise de dados baseado no dataset real **BPI Challenge 2019**, que documenta o processo corporativo ponta a ponta de **Purchase-to-Pay (Req-to-Pay)** com **1.595.923 eventos**.

---

## 1. Estrutura da Camada Bronze (Segregação por Evento)

A tabela de origem `public.bpi_2019_raw` foi particionada e segregada no schema `bronze` em **42 tabelas dedicadas**, correspondendo exatamente a cada `concept_name` distinto. Essa abordagem garante:
- **Imutabilidade e Fidelidade**: 100% dos registros e atributos originais mantidos intactos.
- **Isolamento de Domínio**: Cada evento do fluxo de compras pode ser auditado, inspecionado e limpo de forma independente.
- **Performance de Consulta**: Consultas na camada Silver processam apenas as tabelas dos eventos necessários sem varredura completa da tabela bruta de 1,6 milhão de linhas.

### Top 15 Principais Eventos / Tabelas da Camada Bronze:

| # | Tabela Bronze | Evento (`concept_name`) | Volume de Registros |
| :-: | :--- | :--- | :-: |
| 01 | `bronze.raw_record_goods_receipt` | Record Goods Receipt | 314.097 |
| 02 | `bronze.raw_create_purchase_order_item` | Create Purchase Order Item | 251.734 |
| 03 | `bronze.raw_record_invoice_receipt` | Record Invoice Receipt | 228.760 |
| 04 | `bronze.raw_vendor_creates_invoice` | Vendor creates invoice | 219.919 |
| 05 | `bronze.raw_clear_invoice` | Clear Invoice | 194.393 |
| 06 | `bronze.raw_record_service_entry_sheet` | Record Service Entry Sheet | 164.975 |
| 07 | `bronze.raw_remove_payment_block` | Remove Payment Block | 57.136 |
| 08 | `bronze.raw_create_purchase_requisition_item` | Create Purchase Requisition Item | 46.592 |
| 09 | `bronze.raw_receive_order_confirmation` | Receive Order Confirmation | 32.065 |
| 10 | `bronze.raw_change_quantity` | Change Quantity | 21.449 |
| 11 | `bronze.raw_change_price` | Change Price | 12.423 |
| 12 | `bronze.raw_delete_purchase_order_item` | Delete Purchase Order Item | 8.875 |
| 13 | `bronze.raw_change_approval_for_purchase_order` | Change Approval for Purchase Order | 7.541 |
| 14 | `bronze.raw_cancel_invoice_receipt` | Cancel Invoice Receipt | 7.096 |
| 15 | `bronze.raw_vendor_creates_debit_memo` | Vendor creates debit memo | 6.255 |

*(Demais 27 tabelas cobrem cancelamentos, alterações de moeda, termos de pagamento e eventos de SRM).*

---

## 2. Dicionário de Colunas Originais (Raw Schema)

Todas as 42 tabelas Bronze preservam as 21 colunas originais do BPI Challenge 2019:

1. `user` (`text`): Identificador do usuário que executou o evento (humano ou batch/robô).
2. `org_resource` (`text`): Recurso organizacional ou perfil operacional associado.
3. `concept_name` (`text`): Nome da atividade/evento do ciclo de compras.
4. `cumulative_net_worth_(eur)` (`double precision`): Valor financeiro líquido acumulado do pedido em Euros.
5. `time_timestamp` (`timestamptz`): Carimbo de data/hora exato da ocorrência do evento.
6. `case_spend_area_text` (`text`): Macroárea de compras / gastos corporativos.
7. `case_sub_spend_area_text` (`text`): Subcategoria de gastos (ex: Facilities, Matérias-Primas, TI).
8. `case_spend_classification_text` (`text`): Classificação do gasto (Direto, Indireto, MRO).
9. `case_company` (`text`): Código da empresa/subsidiária compradora.
10. `case_document_type` (`text`): Tipo do documento no ERP (Standard PO, Framework Order, etc.).
11. `case_purchasing_document` (`text`): Número oficial do pedido de compra (`PO Number`).
12. `case_purch._doc._category_name` (`text`): Categoria do documento de compras.
13. `case_vendor` (`text`): Código do fornecedor.
14. `case_item` (`text`): Número da linha/item dentro do pedido de compra.
15. `case_item_type` (`text`): Tipo do item cadastrado.
16. `case_item_category` (`text`): Categoria de compras do item contratado.
17. `case_source` (`text`): Sistema de origem do registro no ERP.
18. `case_name` (`text`): Identificador único do caso / processo (ex: `PO_Item`).
19. `case_gr_based_inv._verif.` (`boolean`): Flag que indica se a fatura exige conferência prévia da entrada física de mercadoria (*Three-Way Match*).
20. `case_concept_name` (`text`): Chave composta do caso.
21. `case_goods_receipt` (`boolean`): Flag indicativa se houve recebimento de mercadoria para o caso.
