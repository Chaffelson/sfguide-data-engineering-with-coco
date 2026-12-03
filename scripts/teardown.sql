-- Removes everything scripts/setup.sql, scripts/repair_setup.sql, scripts/ci_setup.sql and the deploys created.
--   snow sql -c <connection> --role ACCOUNTADMIN -D user=<your user> -f scripts/teardown.sql
-- Afterwards, remove your fork from the Cortex Code GitHub integration's write prefixes if you added it
-- (SET replaces the whole list, so restate the other entries).
USE ROLE ACCOUNTADMIN;

-- The database holds the dbt project, the DCM project, the agent, the task graph, the skill entry and the tables.
DROP DATABASE IF EXISTS DEMO_DB;

DROP USER IF EXISTS DEMO_CI;
DROP NETWORK POLICY IF EXISTS DEMO_CI_GITHUB_ACTIONS;

REVOKE IMPERSONATE ON USER IDENTIFIER('<% user %>') FROM ROLE DEMO_ROLE;
DROP WAREHOUSE IF EXISTS DEMO_WH;
DROP ROLE IF EXISTS DEMO_ROLE;

-- Should all be empty.
SHOW DATABASES LIKE 'DEMO_DB';
SHOW WAREHOUSES LIKE 'DEMO_WH';
SHOW ROLES LIKE 'DEMO_ROLE';
SHOW USERS LIKE 'DEMO_CI';
SHOW NETWORK POLICIES LIKE 'DEMO_CI_GITHUB_ACTIONS';
