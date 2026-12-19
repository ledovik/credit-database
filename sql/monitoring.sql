-- Запуск под владельцем лабораторного стенда с pg_stat_statements.
SELECT left(query, 160) AS statement, calls, round(total_exec_time::numeric, 2) AS total_ms
FROM public.pg_stat_statements
WHERE dbid = (SELECT oid FROM pg_database WHERE datname=current_database())
ORDER BY calls DESC LIMIT 10;

SELECT left(query, 160) AS statement, calls, round(total_exec_time::numeric, 2) AS total_ms,
       round(mean_exec_time::numeric, 2) AS mean_ms, shared_blks_read, temp_blks_written
FROM public.pg_stat_statements
WHERE dbid = (SELECT oid FROM pg_database WHERE datname=current_database())
ORDER BY total_exec_time DESC LIMIT 10;

SELECT relname, indexrelname, idx_scan, idx_tup_read, idx_tup_fetch
FROM pg_stat_user_indexes WHERE schemaname = 'credit'
ORDER BY idx_scan DESC, indexrelname;

SELECT relname, seq_scan, idx_scan, n_live_tup, n_dead_tup,
       pg_table_size(relid) AS table_bytes, pg_indexes_size(relid) AS index_bytes,
       pg_total_relation_size(relid) AS total_bytes
FROM pg_stat_user_tables WHERE schemaname = 'credit'
ORDER BY total_bytes DESC;

SELECT current_database(), pg_size_pretty(pg_database_size(current_database())) AS db_size;
