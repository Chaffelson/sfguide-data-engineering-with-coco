---
name: dbt-pipeline-repair
description: Diagnose a failed run of a dbt project object in Snowflake and, for a code bug, open a minimal fix pull request; for anything else report the cause. Use when asked to investigate, triage or fix a failed dbt project run, or when a repair trigger payload arrives.
---

# dbt pipeline repair

Works the same in CoCo Desktop and in the cloud agent. The pipeline's facts (dbt project object, warehouse, repo, project path) come from the repo's `dbt/AGENTS.md`. The caller gives the run mode: `LIVE` opens a PR; anything else is a dry run.

## 1. Load the pipeline context
- Cloud agent: `git clone --depth 50 https://github.com/<repo> /tmp/repo`. If that fails, `gh repo clone <repo> /tmp/repo -- --depth 50`. Never clone under `/workspace`.
- Desktop: use the open checkout.
- Read `dbt/AGENTS.md` in full. If it's missing, stop and say so. Don't guess object names.

## 2. Find the failure
- If the caller listed failed runs, use them. Otherwise read `TABLE(<DB>.INFORMATION_SCHEMA.DBT_PROJECT_EXECUTION_HISTORY(OBJECT_NAME => '<NAME>', OBJECT_TYPE => 'DBT PROJECT', DATABASE => '<DB>', SCHEMA => '<SCHEMA>', START_TIME_RANGE_START => DATEADD('hour', -24, CURRENT_TIMESTAMP())))`, selecting `query_id, state, command, args, error_code, query_end_time, LEFT(error_message, 400)`.
- Nothing failed since the last success? Report that and stop.
- `SELECT SYSTEM$GET_DBT_LOG('<query_id>');` gives the failing model, the error and the compiled SQL.

## 3. Classify
- **Code bug** (a model's SQL is wrong: invalid identifier, bad join, wrong reference): check the source columns with `SELECT column_name FROM <source db>.INFORMATION_SCHEMA.COLUMNS WHERE table_schema = '<source schema>' AND table_name = '<table>'`, then go to step 4.
- **Anything else** (missing object, access, data): write the cause and the action for the owner. No PR.

## 4. Fix (code bugs only)
1. Set the commit author: `git -C /tmp/repo config user.name "$(gh api user --jq .login)"` and `git -C /tmp/repo config user.email "$(gh api user --jq .login)@users.noreply.github.com"`.
2. Find the commit that introduced the bad text: `git log -S'<bad text>' --format='%h %an %ad %s' -- <model file>`.
3. Already fixed? `git fetch origin`. If the bad text is gone from `origin/main`, don't open a PR; report the fixing commit. If an open PR (`gh pr list --state open`) already makes the same change, link it and stop.
4. Branch `repairagent/<model>-<first 8 chars of query_id>` from `main`. Make the minimal edit under the project path.
5. Validate: take the compiled SQL from the log, apply the same change, and run `EXPLAIN` on the bare `SELECT`. If it fails, don't open the PR; report the error.
6. LIVE only: commit `fix(dbt): <change> in <model>`, push the branch, and `gh pr create --base main --head <branch>`. The body has the failing query id, the error line, the cause, the introducing commit and the validation result, and ends with "Opened by the repair agent. Review before merging; merging to main deploys the fix."
   Dry run: stop before the push and report the branch, title, diff and body.

## Rules
- SQL: reads only, after `USE WAREHOUSE <WAREHOUSE>`. No DDL, no DML, no `EXECUTE DBT PROJECT`, no task changes, no `USE ROLE`.
- GitHub: never push to `main`, force-push, merge, approve or close a PR, or edit `.github/`. Change only files under the project path, with the minimal diff.

## Report
Run mode; the failing query id; code bug or not; the cause; the PR URL, the existing PR, or why there is none (dry run: the branch, title and diff).
