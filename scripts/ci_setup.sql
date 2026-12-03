-- One-time ACCOUNTADMIN setup for CI: a service user that GitHub Actions signs in as with OIDC,
-- trusting pushes to main on your fork only. No stored secrets.
--   snow sql -c <connection> --role ACCOUNTADMIN -D github_repo=<owner>/<repo> -f scripts/ci_setup.sql
USE ROLE ACCOUNTADMIN;

CREATE USER IF NOT EXISTS DEMO_CI
    TYPE = SERVICE
    DEFAULT_ROLE = DEMO_ROLE
    DEFAULT_WAREHOUSE = DEMO_WH
    WORKLOAD_IDENTITY = (
        TYPE = OIDC
        ISSUER = 'https://token.actions.githubusercontent.com'
        SUBJECT = 'repo:<% github_repo %>:ref:refs/heads/main'
    )
    COMMENT = 'GitHub Actions CI: deploys the dbt project and starts the build on push to main. OIDC only.';
GRANT ROLE DEMO_ROLE TO USER DEMO_CI;
