# IBM TechXchange 2026: From Deployed to Governed — Day 2 Operations with Terraform & Vault


This reference guide accompanies the IBM TechXchange presentation **"From Deployed to Governed: Day 2 Operations with Terraform & Vault"**. It provides technical attendees with an architectural map, operational walkthrough, code references, and validation boundaries for the Day 2 governance patterns demonstrated during the session.

---

## 1. Overview & Business Problem

Provisioning infrastructure with Infrastructure as Code (Day 1) is a solved problem for most teams. The real operational complexity emerges during **Day 2 operations**:

- **Incident-driven drift:** An on-call engineer scales an Amazon ECS service directly via the AWS Console or CLI during high traffic or an active outage.
- **Divergence from code:** Infrastructure drifts from the codified baseline stored in version control.
- **Uncontrolled or blind remediation:** Reverting drift blindly can crash production if the higher capacity is still required, while adopting changes without review bypasses security and capacity policies.
- **Credential proliferation:** Day 2 automation often relies on static cloud credentials or overly permissive IAM roles.
- **Lack of operational verification:** A successful `terraform apply` only confirms API calls completed, not whether the target service actually converged to a healthy, stable state.

This repository demonstrates how to bring drifted infrastructure back under control using a governed Day 2 pipeline:

```
[ Drifting Workload ]
         │
         ▼
[ HCP Terraform Health / Drift Detection ]
         │
         ▼
[ Policy Gate (tfpolicy / Capacity Bounds) ]
         │
         ▼
[ Human Approval & Baseline Codification ]
         │
         ▼
[ Dynamic Credential Exchange (HCP Vault) ]
         │
         ▼
[ Operational Verification (Terraform Actions + Lambda) ]
```

---

## 2. Two Distinct Validated Sequences

To maintain technical integrity and clear evidence boundaries, this reference architecture separates two distinct operational sequences that were validated independently. **These are not a single continuous execution.**

```mermaid
flowchart TD
    subgraph SeqA [Sequence A: Historical Drift Remediation & Policy Enforcement]
        A1[Incident / Out-of-band Scale: 3 to 6 tasks] --> A2[HCP Terraform Health detects Drift]
        A2 --> A3[Decision: Codify baseline to 6 tasks]
        A3 --> A4[tfpolicy evaluates prod-capacity bounds: 2 to 10]
        A4 --> A5[Human Review & Approval Gate]
        A5 --> A6[Terraform Apply updates baseline to 6 tasks]
    end

    subgraph SeqB [Sequence B: Standalone Action Verification with Vault Dynamic Auth]
        B1[HCP Terraform Run triggered] --> B2[JWT Auth to HCP Vault via Workload Identity]
        B2 --> B3[Vault AWS Secrets Engine assumes IAM Role via STS]
        B3 --> B4[Terraform Action invoked: verify_ecs_health]
        B4 --> B5[Read-only Lambda executes ecs:DescribeServices]
        B5 --> B6[Logs tail ECS_HEALTH_VERDICT: PASS / Convergence Verified]
    end

    SeqA -.->|Precedes chronologically| SeqB
```

### Sequence A: Governed Drift Remediation, Policy Enforcement & Approval

*Note: This sequence was executed historically using the workspace's previous AWS authentication configuration before the Vault Dedicated integration was introduced.*

1. **Drift Event:** An ECS Fargate service (`payments-api`) initially declared at `desired_count = 3` was manually scaled to `6` tasks in AWS to handle sudden workload demand.
2. **Drift Detection:** HCP Terraform Health evaluated the workspace against live AWS state and flagged that `aws_ecs_service.api` had drifted (`desired_count` changed outside Terraform).
3. **Remediation Strategy (Codify vs. Revert):** Rather than reverting to 3 (which would risk service degradation), the engineering team submitted a pull request updating `desired_count` from `3` to `6` in [`terraform/app-platform/main.tf`](../terraform/app-platform/main.tf).
4. **Policy Enforcement (`tfpolicy`):** HCP Terraform evaluated the plan against [`policies/tfpolicy/prod-capacity.policy.hcl`](../policies/tfpolicy/prod-capacity.policy.hcl). The rule checks that ECS task capacity stays within safe production bounds (between 2 and 10 tasks). Because 6 is within bounds, the policy check passed.
5. **Human Approval Gate:** A speculative plan report was reviewed by platform operators, who authorized the baseline update.
6. **Apply:** Terraform applied the plan, codifying 6 tasks as the official declared baseline and resolving the drift alert.

### Sequence B: Standalone Action Execution with Vault Dynamic Credentials

*Note: This sequence represents a later, separate run ([`run-Fp3276oGB6jbwVvN`](techxchange-evidence.md)) validating Vault-backed dynamic authentication and post-remediation health verification.*

1. **Dynamic Credential Issuance:**
   - The HCP Terraform run presented its OIDC Workload Identity token (`aud = vault.workload.identity`) to HCP Vault Dedicated.
   - Vault validated the token against the workspace identity subject (`organization:Vearadyn:project:ai-infra-copilot:workspace:ai-infra-copilot:run_phase:*`).
   - Vault issued a temporary Vault token, then invoked the AWS secrets engine to call `sts:AssumeRole` for the execution role `hcp-vault-ai-infra-copilot`.
   - Short-lived AWS STS credentials (15-minute TTL) were injected directly into the runner environment. No static AWS credentials were stored in the workspace.
2. **Zero Infrastructure Modification:**
   - The plan evaluated the entire state as `no-op` (`0 added, 0 changed, 0 destroyed`), confirming the codified infrastructure matched reality.
3. **Standalone Terraform Action Invocation:**
   - The run invoked the Terraform Action declared in [`terraform/app-platform/verify-ecs-health.tf`](../terraform/app-platform/verify-ecs-health.tf): `action.aws_lambda_invoke.verify_ecs_health`.
   - The AWS provider invoked the dedicated verification Lambda function (`payments-production-verify-ecs-health`).
4. **Read-Only Verification:**
   - The Lambda handler ([`handler.py`](../terraform/app-platform/lambda/verify_ecs_health/handler.py)) called `ecs:DescribeServices` against the cluster.
   - It confirmed all stability criteria: `status: ACTIVE`, `desiredCount: 6`, `runningCount: 6`, `pendingCount: 0`, and active deployment state `COMPLETED`.
5. **Verdict Output:**
   - Using `log_type = "Tail"`, the Action captured the single-line summary `ECS_HEALTH_VERDICT` from the Lambda logs:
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

---

## 3. Note on Enhanced Search / S3 Asset Adoption Demo

During the session, an additional demonstration illustrates using HCP Terraform Enhanced Search to discover unmanaged cloud resources (specifically an existing S3 asset bucket `sterling-property-assets-unmanaged`, imported as `aws_s3_bucket.sterling_property_assets_0` in [`terraform/app-platform/main.tf`](../terraform/app-platform/main.tf)) and generate Terraform import blocks.

**Scope Distinction:** This import workflow demonstrates Day 2 brownfield resource adoption and tag compliance for newly imported assets ([`policies/tfpolicy/s3-tags.policy.hcl`](../policies/tfpolicy/s3-tags.policy.hcl)). It is an independent capability demonstration and is **not** part of the ECS capacity drift remediation pipeline.

---

## 4. Repository Code Map & Key Files

| Component | Path | Description |
| :--- | :--- | :--- |
| **ECS Infrastructure** | [`terraform/app-platform/main.tf`](../terraform/app-platform/main.tf) | Fargate ECS cluster, task definition, log group, and `aws_ecs_service` baseline. |
| **Action & Lambda Config** | [`terraform/app-platform/verify-ecs-health.tf`](../terraform/app-platform/verify-ecs-health.tf) | Declares Lambda function, scoped IAM role, log group, and `action "aws_lambda_invoke"`. |
| **Verification Logic** | [`terraform/app-platform/lambda/verify_ecs_health/handler.py`](../terraform/app-platform/lambda/verify_ecs_health/handler.py) | Python 3.12 handler performing non-mutating `ecs:DescribeServices` checks. |
| **Verifier Unit Tests** | [`terraform/app-platform/lambda/verify_ecs_health/tests/test_handler.py`](../terraform/app-platform/lambda/verify_ecs_health/tests/test_handler.py) | 21 unit tests validating verdict generation and failure handling without AWS access. |
| **Capacity Policy** | [`policies/tfpolicy/prod-capacity.policy.hcl`](../policies/tfpolicy/prod-capacity.policy.hcl) | `tfpolicy` rule enforcing ECS `desired_count` limits (2 to 10 tasks). |
| **Asset Tag Policy** | [`policies/tfpolicy/s3-tags.policy.hcl`](../policies/tfpolicy/s3-tags.policy.hcl) | `tfpolicy` rule enforcing required tags on imported S3 assets. |
| **Action Deep-Dive** | [`docs/ecs-health-verification.md`](ecs-health-verification.md) | Architectural details on Terraform Actions, `log_type = "Tail"`, and error trapping. |
| **Recorded Evidence** | [`docs/techxchange-evidence.md`](techxchange-evidence.md) | CloudTrail logs, run IDs, and verdict payloads captured from the live proof runs. |

---

## 5. Reproducibility & Environment Setup

This repository contains both immediately runnable local assets and reference patterns that depend on external cloud platforms:

### A. Code You Can Run Locally Today
- **Unit Tests:** You can run and inspect the Python verification tests locally without credentials:
  ```bash
  python3 -m unittest discover -s terraform/app-platform/lambda/verify_ecs_health/tests
  ```
- **Infrastructure adoption tests:** The separate [adoption validation wrapper](../terraform/infrastructure-adoption/README.md) runs mocked Terraform tests and policy fixtures. The former Node fixture-report prototype has been removed.

### B. Cloud & Platform Requirements (Not Turnkey)
To reproduce the live cloud workflow demonstrated on stage, the following prerequisites are required:
- **Terraform CLI & Provider:** Terraform `>= 1.14.0` (required for the `action` block and `-invoke` flag) and AWS Provider `~> 6.67.0`.
- **HCP Terraform / Terraform Enterprise:** Standard tier or higher (for Terraform Actions UI and Workload Identity OIDC).
- **HCP Vault Dedicated:** Admin access to configure the JWT auth backend (`auth/jwt`), policy (`tfc-aws`), and AWS secrets engine (`aws/`).
- **AWS IAM Setup:**
  - *Bootstrap Credential:* A single long-lived IAM access key held securely by Vault's AWS secrets engine (used strictly to call `sts:AssumeRole`).
  - *Run Role:* An IAM role (`hcp-vault-ai-infra-copilot`) that the Vault engine assumes to mint 15-minute temporary session tokens for Terraform runners.
  - *Lambda Execution Role:* An IAM role granting the verifier Lambda function read-only `ecs:DescribeServices` permissions scoped strictly to the target ECS service ARN.

---

## 6. Key Evidence, Boundaries & Limitations

When reviewing this implementation, keep the following technical boundaries in mind:

1. **Standalone Action Invocation (No `action_trigger`):**
   The verification action is intentionally declared without an `action_trigger` block. It does not automatically run after every apply. It is triggered on demand via the CLI (`terraform apply -invoke=action.aws_lambda_invoke.verify_ecs_health`), API, or HCP Terraform UI.
2. **Service Stability vs. Application Health:**
   The verification Lambda checks **service and task convergence** (desired task count matches running count, 0 pending, deployment rollout COMPLETED). Because this reference service does not provision an Application Load Balancer (ALB) or target group, this check does **not** evaluate application HTTP response codes or synthetic endpoints.
3. **Private Evidence Runs:**
   Specific run IDs referenced in documentation (such as `run-Fp3276oGB6jbwVvN`) were recorded in a private HCP Terraform organization (`Vearadyn`) and are provided as point-in-time evidence.
4. **CloudTrail & Vault Audit Visibility:**
   AWS CloudTrail confirms `sts:AssumeRole` calls from the Vault engine user with session names matching the HCP Terraform run ID. CloudTrail data events for individual Lambda invocations are not logged by default. Vault internal audit logs were not exported.
5. **Educational Reference Architecture:**
   This codebase is designed as an educational reference architecture for Day 2 operational patterns and is not a packaged or turnkey customer solution.
