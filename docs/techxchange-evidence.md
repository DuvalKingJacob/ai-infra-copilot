# TechXchange evidence: standalone ECS verification Action

Recorded 2026-10-21 (UTC) for the `payments-production/payments-api` ECS
service. This is historical run evidence, not a current health check.

## What the run showed

| Claim | Evidence |
| --- | --- |
| A standalone Action was invoked | `action.aws_lambda_invoke.verify_ecs_health`, one invocation |
| Terraform changed no infrastructure | 0 added, 0 changed, 0 destroyed |
| ECS matched the approved baseline | Verifier status `PASS`, shown below |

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

`PASS` means the service was stable at the time of the run: counts matched,
nothing was pending, and the deployment was complete. It does not mean the
application was healthy. The service was checked again after the run and still
showed 6 desired, 6 running, 0 pending, with task definition `payments-api:2`.

## Evidence limits

- This invocation was separate from the earlier drift-remediation and human
  review sequence. Do not present them as one continuous run.
- The run recorded no infrastructure changes. It does not establish current ECS
  status or prove the workspace can run with its current credentials.
- Lambda invocation data events were not enabled, so the exact AWS session used
  for `InvokeFunction` was not directly observed.
- Configure and verify AWS credentials on the HCP Terraform workspace before
  repeating the Action.
