-- Publishes the repair skill as a new version of its catalog entry (created by scripts/repair_setup.sql).
-- Run as DEMO_ROLE from the repo root; PUT needs the Snowflake CLI, not a Snowsight worksheet:
--   snow sql -c <connection> --role DEMO_ROLE -D repo_root="$(pwd)" -f scripts/publish_skill.sql
-- The agent references the entry without a version, so it picks up the new one.
ALTER CORTEX EXTENSION DEMO_DB.TPCH_TRANSFORMED.DBT_PIPELINE_REPAIR ADD LIVE VERSION LAB FROM LAST;
-- The live version starts as a copy of the last one; clear it so deleted files go too.
REMOVE 'snow://cortex_extension/DEMO_DB.TPCH_TRANSFORMED.DBT_PIPELINE_REPAIR/versions/live/skills/dbt-pipeline-repair/';
PUT 'file://<% repo_root %>/.snowflake/cortex/skills/dbt-pipeline-repair/*'
    'snow://cortex_extension/DEMO_DB.TPCH_TRANSFORMED.DBT_PIPELINE_REPAIR/versions/live/skills/dbt-pipeline-repair/'
    AUTO_COMPRESS = FALSE OVERWRITE = TRUE;
ALTER CORTEX EXTENSION DEMO_DB.TPCH_TRANSFORMED.DBT_PIPELINE_REPAIR COMMIT DESCRIPTION = $$lab$$;
