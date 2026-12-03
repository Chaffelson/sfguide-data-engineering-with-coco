-- One-time ACCOUNTADMIN setup for CI: a service user that GitHub Actions signs in as with OIDC,
-- trusting pushes to main on your fork only. No stored secrets.
-- github_subject is the subject GitHub puts in its OIDC token. Newer repos include the owner and
-- repo IDs: repo:<owner>@<owner id>/<repo>@<repo id>:ref:refs/heads/main. The first failed CI run
-- prints the exact value.
--   snow sql -c <connection> --role ACCOUNTADMIN -D github_subject='<subject>' -f scripts/ci_setup.sql
USE ROLE ACCOUNTADMIN;

CREATE USER IF NOT EXISTS DEMO_CI
    TYPE = SERVICE
    DEFAULT_ROLE = DEMO_ROLE
    DEFAULT_WAREHOUSE = DEMO_WH
    WORKLOAD_IDENTITY = (
        TYPE = OIDC
        ISSUER = 'https://token.actions.githubusercontent.com'
        SUBJECT = '<% github_subject %>'
    )
    COMMENT = 'GitHub Actions CI: deploys the dbt project and starts the build on push to main. OIDC only.';
GRANT ROLE DEMO_ROLE TO USER DEMO_CI;

-- Let the CI user in from GitHub Actions runners only, whatever the account's own network policy.
CREATE NETWORK POLICY IF NOT EXISTS DEMO_CI_GITHUB_ACTIONS
    ALLOWED_NETWORK_RULE_LIST = ('SNOWFLAKE.NETWORK_SECURITY.GITHUBACTIONS_GLOBAL')
    COMMENT = 'GitHub Actions runners, for DEMO_CI.';
ALTER USER DEMO_CI SET NETWORK_POLICY = DEMO_CI_GITHUB_ACTIONS;
