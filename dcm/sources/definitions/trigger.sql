-- Finalizer of TPCH_PIPELINE and the repair trigger. Runs after every graph run and returns early
-- unless the dbt build failed. It runs EXECUTE AS USER {{operator_user}} because the agent's GitHub
-- access comes from that user's GitHub link; its owner needs EXECUTE TASK and IMPERSONATE on that user
-- (scripts/repair_setup.sql). Rehearse without a PR:
--   EXECUTE TASK GRAPH {{db}}.{{schema}}.TPCH_PIPELINE USING CONFIG = $${"run_mode": "DRY_RUN"}$$;
DEFINE TASK {{db}}.{{schema}}.TPCH_REPAIR_TRIGGER
    WAREHOUSE = {{warehouse}}
    USER_TASK_TIMEOUT_MS = 3600000
    COMMENT = 'Finalizer of TPCH_PIPELINE. When the dbt build of {{db}}.{{schema}}.{{dbt_project}} failed, hands the failed runs to DBT_REPAIR_AGENT, which opens a fix PR or reports the cause.'
    EXECUTE AS USER {{operator_user}}
AS
DECLARE
    run_mode VARCHAR;
    window_start TIMESTAMP_LTZ;
    n_failures INTEGER DEFAULT 0;
    failures_text VARCHAR;
    build_failed INTEGER DEFAULT 0;
    prompt VARCHAR;
    body VARCHAR;
    stmt VARCHAR;
    resp VARCHAR;
    final_text VARCHAR;
    summary VARCHAR;
BEGIN
    SELECT COUNT(*) INTO :build_failed
    FROM TABLE({{db}}.INFORMATION_SCHEMA.TASK_HISTORY(
        SCHEDULED_TIME_RANGE_START => DATEADD('hour', -24, CURRENT_TIMESTAMP()),
        RESULT_LIMIT => 1000))
    WHERE graph_run_group_id = SYSTEM$TASK_RUNTIME_INFO('CURRENT_TASK_GRAPH_RUN_GROUP_ID')
      AND name = 'TPCH_DBT_BUILD'
      AND state = 'FAILED';
    IF (build_failed = 0) THEN
        summary := 'dbt build succeeded: no repair';
        CALL SYSTEM$SET_RETURN_VALUE(:summary);
        RETURN summary;
    END IF;

    USE ROLE {{role}};
    USE SECONDARY ROLES NONE;

    run_mode := IFF(UPPER(REPLACE(COALESCE(SYSTEM$GET_TASK_GRAPH_CONFIG('run_mode')::STRING, 'LIVE'), '"', '')) = 'LIVE',
                    'LIVE', 'DRY_RUN');
    window_start := COALESCE(
        TO_TIMESTAMP_LTZ(SYSTEM$TASK_RUNTIME_INFO('CURRENT_TASK_GRAPH_ORIGINAL_SCHEDULED_TIMESTAMP')),
        DATEADD('minute', -15, CURRENT_TIMESTAMP()));

    SELECT COUNT(*),
           LISTAGG('- query_id=' || query_id || ' | command=`' || cmd || '` | ended='
                   || TO_VARCHAR(query_end_time, 'YYYY-MM-DD HH24:MI:SS TZH:TZM')
                   || '\n  error: ' || LEFT(err, 1200), '\n') WITHIN GROUP (ORDER BY query_end_time DESC)
      INTO :n_failures, :failures_text
    FROM (
        SELECT query_id, query_end_time,
               command || IFF(COALESCE(args, '') = '', '', ' ' || args) AS cmd,
               REGEXP_REPLACE(COALESCE(error_message, ''), '\\x1b\\[[0-9;]*m', '') AS err
        FROM TABLE({{db}}.INFORMATION_SCHEMA.DBT_PROJECT_EXECUTION_HISTORY(
            OBJECT_NAME => '{{dbt_project}}',
            OBJECT_TYPE => 'DBT PROJECT',
            DATABASE => '{{db}}',
            SCHEMA => '{{schema}}',
            START_TIME_RANGE_START => DATEADD('hour', -2, :window_start)))
        WHERE state <> 'SUCCESS'
          AND COALESCE(error_code, '') NOT IN ('000604', '090230')
          AND query_end_time > :window_start);

    IF (n_failures = 0) THEN
        summary := 'run_mode=' || run_mode || ' failures=0 since ' || TO_VARCHAR(window_start);
        CALL SYSTEM$SET_RETURN_VALUE(:summary);
        RETURN summary;
    END IF;

    prompt := 'dbt Repair Agent: triggered by {{db}}.{{schema}}.TPCH_REPAIR_TRIGGER'
         || '\nRUN_MODE: ' || run_mode
         || '\ndbt project: {{db}}.{{schema}}.{{dbt_project}}'
         || '\nRepository: {{github_repo}}'
         || '\nRepository path: dbt'
         || '\nWarehouse: {{warehouse}}'
         || '\n\nFailed runs (' || n_failures || ', newest first):\n' || COALESCE(failures_text, '');

    body := TO_JSON(OBJECT_CONSTRUCT('messages', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT(
        'role', 'user',
        'content', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('type', 'text', 'text', prompt))))));

    -- DATA_AGENT_RUN takes only a literal body, so build the statement as a string.
    stmt := 'SELECT SNOWFLAKE.CORTEX.DATA_AGENT_RUN(''{{db}}.{{schema}}.DBT_REPAIR_AGENT'', '''
         || REPLACE(REPLACE(body, '\\', '\\\\'), '''', '''''')
         || ''', TRUE) AS RESP';
    BEGIN
        LET rs RESULTSET := (EXECUTE IMMEDIATE :stmt);
        LET c1 CURSOR FOR rs;
        FOR r IN c1 DO
            resp := r.RESP;
        END FOR;
    EXCEPTION
        WHEN OTHER THEN
            resp := NULL;
            final_text := 'agent run failed: ' || LEFT(SQLERRM, 500);
    END;

    IF (resp IS NOT NULL) THEN
        SELECT MAX_BY(f.value:text::VARCHAR, f.index) INTO :final_text
        FROM TABLE(FLATTEN(INPUT => TRY_PARSE_JSON(:resp):content)) f
        WHERE f.value:type::VARCHAR = 'text';
    END IF;

    summary := 'run_mode=' || run_mode || ' failures=' || n_failures
         || ' status=' || COALESCE(REGEXP_SUBSTR(final_text, 'REPAIR_AGENT_(OK|FAILED)[^\n]*'),
                                   LEFT(COALESCE(final_text, 'no final message'), 200))
         || '\n--- agent report ---\n' || COALESCE(final_text, '');
    summary := LEFT(summary, 8000);
    CALL SYSTEM$SET_RETURN_VALUE(:summary);
    RETURN summary;
END;
