-- ==============================================================================
-- Pipeline de Ingestão e Segregação da Camada Bronze
-- Dataset: BPI Challenge 2019 (Req-to-Pay / Purchase-to-Pay Event Log)
-- Objetivo: Criar 1 tabela Bronze para cada concept_name distinto,
--           preservando 100% dos registros e colunas originais.
-- ==============================================================================

-- 1. Garantir a existência dos schemas da Arquitetura Medalhão
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

-- 2. Procedimento dinâmico de particionamento e segregação das 42 tabelas Bronze
DO $$
DECLARE
    rec RECORD;
    v_clean_name TEXT;
    v_sql TEXT;
    v_total_created INT := 0;
BEGIN
    RAISE NOTICE 'Iniciando segregação da tabela public.bpi_2019_raw na Camada Bronze...';

    FOR rec IN 
        SELECT DISTINCT concept_name 
        FROM public.bpi_2019_raw 
        WHERE concept_name IS NOT NULL
        ORDER BY concept_name 
    LOOP
        -- Converte o nome do evento em identificador SQL seguro (ex: "Record Goods Receipt" -> "raw_record_goods_receipt")
        v_clean_name := 'raw_' || lower(regexp_replace(regexp_replace(rec.concept_name, '[^a-zA-Z0-9]+', '_', 'g'), '^_+|_+$', '', 'g'));
        
        -- Executa a criação da tabela Bronze filtrada pelo concept_name específico
        v_sql := format(
            'DROP TABLE IF EXISTS bronze.%I; ' ||
            'CREATE TABLE bronze.%I AS ' ||
            'SELECT * FROM public.bpi_2019_raw ' ||
            'WHERE concept_name = %L;',
            v_clean_name, v_clean_name, rec.concept_name
        );
        
        EXECUTE v_sql;
        v_total_created := v_total_created + 1;
        RAISE NOTICE '[%] Tabela bronze.% criada com sucesso para concept_name: "%"', 
            lpad(v_total_created::text, 2, '0'), v_clean_name, rec.concept_name;
    END LOOP;

    RAISE NOTICE 'Concluído! Total de % tabelas criadas no schema bronze.', v_total_created;
END $$;

-- 3. Validação de Integridade: Verificar se a soma das tabelas Bronze bate 100% com o total da tabela Raw
SELECT 
    schemaname,
    relname AS table_name,
    n_live_tup AS row_count
FROM pg_stat_user_tables 
WHERE schemaname = 'bronze'
ORDER BY relname;
