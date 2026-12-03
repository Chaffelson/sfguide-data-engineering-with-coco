# TPCH transform pipeline (dbt)

Facts for anyone, human or agent, working on this pipeline. The repair agent reads this file by path.

## Objects
- dbt project object: `DEMO_DB.TPCH_TRANSFORMED.COCO_DE_GUIDE_DBT` (default target `dev`).
- Repo: `github.com/Chaffelson/sfguide-data-engineering-with-coco`, project path `dbt`. A push to `main` deploys the project (`.github/workflows/deploy.yml`) and starts the build.
- Build: task graph `DEMO_DB.TPCH_TRANSFORMED.TPCH_PIPELINE`, root `TPCH_DBT_BUILD` (`dbt build`), finalizer `TPCH_REPAIR_TRIGGER`, which runs the repair agent when the build fails.
- Deployed commit: `SHOW DBT PROJECTS LIKE 'COCO_DE_GUIDE_DBT' IN SCHEMA DEMO_DB.TPCH_TRANSFORMED` (`last_deployed_from`).
- Warehouse: `DEMO_WH`.
- Models: `dbt/models/<model>.sql`, tables in `DEMO_DB.TPCH_TRANSFORMED`.

## Sources
- `SNOWFLAKE_SAMPLE_DATA.TPCH_SF1` (read-only), declared in `dbt/models/_sources.yml`. Real column names are prefixed by table: `c_` customer, `o_` orders, `l_` lineitem, `n_` nation, `r_` region, `s_` supplier, `p_` part, `ps_` partsupp.

## Running the project
- `EXECUTE DBT PROJECT DEMO_DB.TPCH_TRANSFORMED.COCO_DE_GUIDE_DBT ARGS = 'build'`. No packages, so no external access integration.
- Verify a fix: `EXECUTE DBT PROJECT DEMO_DB.TPCH_TRANSFORMED.COCO_DE_GUIDE_DBT ARGS = 'build --select <model>+'`.

## Environment limits
- Use `INFORMATION_SCHEMA` table functions, not `SNOWFLAKE.ACCOUNT_USAGE`: `DEMO_DB.INFORMATION_SCHEMA.DBT_PROJECT_EXECUTION_HISTORY`, `DEMO_DB.INFORMATION_SCHEMA.TASK_HISTORY`.
- `SYSTEM$GET_DBT_LOG('<query_id>')` returns the last 1,000 lines of a run's dbt log.
- If GitHub search returns 403, find a commit's PR with `gh api repos/<repo>/commits/<sha>/pulls`.
