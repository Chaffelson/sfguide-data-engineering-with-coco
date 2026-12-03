-- One-time ACCOUNTADMIN setup for the repair loop, run after scripts/setup.sql.
--   snow sql -c <connection> --role ACCOUNTADMIN -D user=<your user> -f scripts/repair_setup.sql
USE ROLE ACCOUNTADMIN;

-- The DCM project lives in DEMO_DB.DCM, owned by DEMO_ROLE.
CREATE SCHEMA IF NOT EXISTS DEMO_DB.DCM;
GRANT OWNERSHIP ON SCHEMA DEMO_DB.DCM TO ROLE DEMO_ROLE COPY CURRENT GRANTS;

-- The dbt models read the sample data.
GRANT IMPORTED PRIVILEGES ON DATABASE SNOWFLAKE_SAMPLE_DATA TO ROLE DEMO_ROLE;

-- DEMO_ROLE owns the task graph, and its finalizer runs as your user so the agent can use your GitHub link.
GRANT EXECUTE TASK ON ACCOUNT TO ROLE DEMO_ROLE;
GRANT IMPERSONATE ON USER IDENTIFIER('<% user %>') TO ROLE DEMO_ROLE;

-- The agent opens PRs through the Cortex Code GitHub integration.
GRANT USAGE ON INTEGRATION CORTEX_CODE_GITHUB_INTEGRATION TO ROLE DEMO_ROLE;

-- The repair skill's catalog entry. scripts/publish_skill.sql publishes its versions.
CREATE CORTEX EXTENSION IF NOT EXISTS DEMO_DB.TPCH_TRANSFORMED.DBT_PIPELINE_REPAIR TYPE = 'SKILL'
  COMMENT = $$Diagnose a failed dbt project run and open a minimal fix PR, or report the cause.$$;
GRANT OWNERSHIP ON CORTEX EXTENSION DEMO_DB.TPCH_TRANSFORMED.DBT_PIPELINE_REPAIR TO ROLE DEMO_ROLE COPY CURRENT GRANTS;
