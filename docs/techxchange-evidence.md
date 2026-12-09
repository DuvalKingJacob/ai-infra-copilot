# TechXchange evidence: Vault-backed run and standalone Action

Recorded 2026-10-21 (UTC). Account ID masked as `<acct>`. Workspace
`Vearadyn/ai-infra-copilot`, ECS service `payments-production/payments-api`.

Run: https://app.terraform.io/app/Vearadyn/ai-infra-copilot/runs/run-Fp3276oGB6jbwVvN

## What this run shows

| Claim | Evidence |
| --- | --- |
| A standalone Action was invoked | Run `run-Fp3276oGB6jbwVvN`, `invoke-action-addrs = action.aws_lambda_invoke.verify_ecs_health`, `Actions: 1 invoked` |
| Terraform changed nothing | `Resources: 0 added, 0 changed, 0 destroyed` |
| ECS is stable at the approved baseline | `ECS_HEALTH_VERDICT` status `PASS`, below |
| Credentials came from Vault | Two CloudTrail `AssumeRole` events, below |

## ECS_HEALTH_VERDICT (Lambda log, same line in the run log)

```json
{
  "cluster": "payments-production",
  "service": "payments-api",
  "expected_task_count": 6,
  "status": "PASS",
  "failed_checks": [],
  "observed": {
    "desired_count": 6,
    "running_count": 6,
    "pending_count": 0,
    "status": "ACTIVE",
    "deployment_count": 1,
    "deployment_rollout_state": "COMPLETED"
  },
  "summary": "PASS: payments-production/payments-api healthy (desired=6 running=6 pending=0, deployment=COMPLETED)"
}
```

PASS means the service is stable (counts match, nothing pending, deployment
complete). It does not mean the application is healthy.

ECS was checked again after the run: `ACTIVE`, 6 desired, 6 running, 0 pending,
task definition `payments-api:2`, no service events from the invocation window.

## Credential issuance (CloudTrail `AssumeRole`)

| Time (UTC) | Caller | Assumed role | Session name | Duration |
| --- | --- | --- | --- | --- |
| 2026-10-21 01:19:01 | `vault-aws-engine-ai-infra-copilot` | `hcp-vault-ai-infra-copilot` | `terraform-run-Fp3276oGB6jbwVvN` | 900 s |
| 2026-10-21 01:20:02 | `vault-aws-engine-ai-infra-copilot` | `hcp-vault-ai-infra-copilot` | `terraform-run-Fp3276oGB6jbwVvN` | 900 s |

The caller is the IAM user behind Vault's AWS secrets engine, not HCP Terraform's
own OIDC role. The session name carries this run's ID.

## Evidence boundary (say this out loud, or keep it in the notes)

- Two sessions were issued for this run. They line up in time with the plan
  (started 01:18:58) and apply (started 01:19:58) phases, but CloudTrail does not
  label them by phase.
- CloudTrail does not show that the Lambda `InvokeFunction` call used that exact
  session. Lambda invoke is a data event and is not logged by default. It is
  inferred: the run had no other AWS credentials configured.
- Vault's own audit log was not pulled. The Vault side is shown only through the
  AWS-side `AssumeRole` calls.
- Vault holds one long-lived IAM access key, which can only assume this one role.
  Do not claim there are no static secrets.
- ECS tasks are not integrated with Vault. Only Terraform's runs are.
- The Vault AWS user and role, and the `verify-ecs-health` inline policy, were
  created by hand with the AWS CLI, not as code.
- The original drift remediation and human approval happened before the Vault
  integration. This run is a later, separate run. Do not present them as one run.

## Supporting runs

| Run | What it shows |
| --- | --- |
| `run-6x3VBJayLg8BCsUJ` | Plan-only after switching to Vault: 0 add, 0 change, 0 destroy |
| `run-8pPmhL3QrDEnnjuX` | Merge apply, `AccessDenied` on `iam:CreateRole` as `assumed-role/hcp-vault-ai-infra-copilot/...`. Least privilege held. Only the log group was created |
| `run-sdUtEqNg1uWBhvYb` | After the policy was attached: 3 added (role, role policy, Lambda), 0 changed, 0 destroyed |

`vault-aws-test` run `run-CfEz4KLVxCy6DsZu` produced the same assumed-role identity,
but ended `errored` for a reason not investigated. Do not use it as evidence.

## Mask or crop on screen

- Account ID in the task definition, Lambda and role ARNs.
- The IAM access key ID in Vault's AWS engine config, and anything under Vault secrets.
- The Vault hostname in `TFC_VAULT_ADDR`, if you prefer.
