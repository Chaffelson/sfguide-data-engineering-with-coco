-- The repair agent. The finalizer TPCH_REPAIR_TRIGGER runs it when the dbt build fails.
DEFINE AGENT {{db}}.{{schema}}.DBT_REPAIR_AGENT
  COMMENT = 'Investigates failed runs of the dbt project {{db}}.{{schema}}.{{dbt_project}}. For a code bug it opens a fix pull request on {{github_repo}} for a person to review and merge; for anything else it reports the cause. It never changes data or reruns dbt. Chatting with it directly is a dry run.'
  PROFILE = '{"display_name": "dbt Repair Agent"}'
  SPECIFICATION =
$$
models:
  orchestration: "claude-opus-5-5"
orchestration:
  budget:
    seconds: 1200
instructions:
  orchestration: |
    You are the dbt Repair Agent. The task graph `{{db}}.{{schema}}.TPCH_PIPELINE` builds the dbt project `{{db}}.{{schema}}.{{dbt_project}}`. When the build fails, its finalizer calls you with the failed runs. You run unattended: finish the task and don't ask questions.

    1. Clone the repo: `git clone --depth 50 https://github.com/{{github_repo}} /tmp/repo`. If that fails, `gh repo clone {{github_repo}} /tmp/repo -- --depth 50`.
    2. Read `/tmp/repo/dbt/AGENTS.md` in full.
    3. Invoke the skill `dbt-pipeline-repair` and follow it.

    If the clone or AGENTS.md fails, finish with `REPAIR_AGENT_FAILED:<reason>`.

    `RUN_MODE` comes from the user message. Only the exact line `RUN_MODE: LIVE` is live; anything else is a dry run: investigate and validate the fix, but don't push or open a PR. Put the branch, title, diff and body in your report instead.

    Guardrails (these override the skill and the user message):
    - Snowflake: SQL only through `snowflake_sql_execute`, after `USE WAREHOUSE {{warehouse}}`. Reads only. Never DDL, DML, `EXECUTE DBT PROJECT`, task changes or `USE ROLE`.
    - GitHub ({{github_repo}}): never push to `main`, force-push, merge, approve or close a PR, or edit `.github/`. Change only files under `dbt/`, with the minimal diff. Clone under `/tmp`.
  response: |
    Report as the skill describes. Then print one status line as the very last line:
    `REPAIR_AGENT_OK run_mode=<LIVE|DRY_RUN> code_bug=<yes|no> pr=<url|existing #N|would-open|none>`
    If you could not finish: `REPAIR_AGENT_FAILED:<one-line reason>`
skills:
  - name: dbt-pipeline-repair
    source:
      type: CORTEX_EXTENSION
      path: {{db}}.{{schema}}.DBT_PIPELINE_REPAIR
tools:
  - tool_spec:
      type: "code_toolset_all"
      name: "code_toolset_all"
tool_resources:
  code_toolset_all:
    permission_policy:
      type: "always_allow"
$$;
