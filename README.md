# AI-Assisted Terraform Operations

[![CI](https://github.com/DuvalKingJacob/ai-infra-copilot/actions/workflows/ci.yml/badge.svg)](https://github.com/DuvalKingJacob/ai-infra-copilot/actions/workflows/ci.yml)

Reusable demonstrations of infrastructure adoption, policy enforcement, drift remediation, and operational verification with Terraform and HCP Terraform. AI assistants can help inspect configuration, explain plans, and retrieve authorized context; Terraform and HCP Terraform retain execution, state, policy, and approval boundaries.

## Choose a demo

| Workflow | Start here | Evidence and scope |
| --- | --- | --- |
| Infrastructure adoption | [Adoption guide](docs/infrastructure-adoption/README.md) | Independent disposable S3 bucket, discovery, declarative import, and required-tag policy. Local tests passed; dedicated HCP setup completed; live discovery and plan rehearsal pending. |
| ECS drift, policy, and Vault-backed verification | [TechXchange walkthrough](docs/techxchange-walkthrough.md) | Existing application-platform scenario. Historical drift remediation and standalone verification are separate recorded sequences; see the evidence and prerequisites. |
| Stacks learning | [Stacks walkthrough](docs/building-your-first-terraform-stack-walkthrough.md) and [HashiBank companion](docs/hashibank-stacks-companion.md) | This repo's workspace-to-Stacks scaffold uses `terraform_data`; it does not provision VPC/EKS infrastructure. The companion demo is separate. |

## Infrastructure adoption: current rehearsal

**Challenge:** bring an unmanaged bucket under Terraform management and correct missing ownership tags without recreating it.

**Solution:** use the independent [Terraform root](terraform/infrastructure-adoption/README.md) and [required-tag policy](policies/infrastructure-adoption/README.md). The workflow can be run from a terminal or assisted by Codex or IBM Bob; it has no repository Node.js dependency.

**Demo:** follow the [runbook](docs/infrastructure-adoption/runbook.md) for disposable setup, discovery, the noncompliant baseline, the corrected import/tag plan, verification, and cleanup. Use a dedicated workspace and state. Review the plan before approving adoption apply.

**Results:** recorded local validation passed six mocked Terraform tests and thirteen policy fixtures. The dedicated HCP project, workspace, variables, and versioned policy set have been created; policy ingestion reached `ready`. Live discovery, Search-time policy evaluation, plan-time enforcement, and import are still unverified. Setup success is not an end-to-end rehearsal result. See [validation evidence](docs/infrastructure-adoption/validation.md) and [rehearsal status](docs/infrastructure-adoption/live-rehearsal-status.md).

For local validation, use the recorded baseline of Terraform 1.17.3, AWS provider 6.75.0, and tfpolicy 0.5.0, with Bash and internet access for provider/schema downloads:

```sh
terraform/infrastructure-adoption/validate.sh
```

If the binaries are outside PATH:

```sh
TERRAFORM_BIN=/path/to/terraform TFPOLICY_BIN=/path/to/tfpolicy \
  terraform/infrastructure-adoption/validate.sh
```

This wrapper uses a clean temporary configuration and mocked provider tests. It does not run live discovery, plans, imports, or applies. AWS credentials and an approved account are needed for the live workflow; HCP execution additionally requires organization access, a dedicated workspace, dynamic credentials, and the policy setup described in the [implementation plan](docs/infrastructure-adoption/live-implementation-plan.md).

## TechXchange reference

> ### 🏛️ IBM TechXchange 2026 — From Deployed to Governed: Day 2 Operations with Terraform & Vault
>
> If you are attending or reviewing the **IBM TechXchange 2026** session, explore the complete technical walkthrough:
>
> 📖 **[TechXchange Attendee Walkthrough: Day 2 Operations with Terraform & Vault](docs/techxchange-walkthrough.md)**
>
> This walkthrough covers:
> - **Incident Drift to Codified Baseline:** Bringing an out-of-band Amazon ECS scale-out (3 → 6 tasks) under Terraform management.
> - **Policy Enforcement:** Enforcing production capacity boundaries with `tfpolicy`.
> - **Dynamic Vault Authentication:** Exchanging HCP Terraform Workload Identity tokens for ephemeral AWS STS credentials via HCP Vault Dedicated.
> - **Post-Remediation Verification:** Invoking standalone Terraform Actions (`action "aws_lambda_invoke"`) to verify ECS service stability.
> - **Code Map & Evidence:** Direct links to the HCL configuration, verification Lambda handler, unit tests, and validation logs.


The [walkthrough](docs/techxchange-walkthrough.md) separates historical drift remediation from the later standalone Action invocation. The [recorded evidence](docs/techxchange-evidence.md) is point-in-time evidence, not a current health check. The Python Lambda verifies ECS service/task convergence, not HTTP application health.

Run its isolated unit tests without AWS access:

```sh
python3 -m unittest discover -s terraform/app-platform/lambda/verify_ecs_health/tests -v
```

The existing `terraform/app-platform` root is environment-specific: it includes placeholder network defaults and an import targeting the existing Sterling bucket. AWS credentials alone do not make it a disposable quickstart. Inspect its [configuration guide](terraform/app-platform/README.md), workspace/state ownership, and environment inputs before planning against it. Use the dedicated adoption root for the new bucket rehearsal.

## Capability boundaries

- **Terraform CE and providers:** configuration, discovery where the provider supports it, declarative import, plans, apply, and state.
- **HCP Terraform:** the remote workspace, shared run/state context, centrally attached policies, permissions, and manual apply review used by the hosted demo.
- **Terraform Policy:** actual policy configuration and enforcement are separate from the optional Node reviewer's hand-written checks. See the [release-status reconciliation](docs/infrastructure-adoption/release-status.md) for Terraform Policy GA and the separately documented Search-with-Policy preview status.
- **Terraform MCP Server:** optional Registry and authorized HCP access. The [server configuration example](mcp/terraform-mcp.example.json) is independent of the removed simulated Node tool gateway.
- **Agent Skills and AI clients:** assistance with inspection, authoring, and interpretation; they do not supply credentials or replace policy and approval controls. IBM Bob integration has not been validated here.
- **Terraform Enterprise:** not deployed or tested by this rehearsal. Do not infer TFE release support or entitlement from HCP behavior.

## Repository scope

The summer AI/retrieval/authorization prototype has been removed: Node.js application code, synthetic fixtures, browser simulation, SpiceDB setup, and their dedicated documents and fixture reports. Node.js, npm, an embeddings API key, and SpiceDB are not prerequisites for the active demos.

The old `report`, `review`, `drift-report`, `agent`, `tool-check`, `authz-*`, `spicedb-up`, and `terraform-live-*` Make targets are removed. Use the adoption runbook for discovery and plans, and HCP Terraform's actual run and policy results for the hosted demonstration.

See the [repository scope audit](docs/repository-scope-audit.md) for the deletion scope, retained assets, and remaining limitations.

## Validation and CI coverage

The GitHub Actions workflow runs `make ci`: Terraform formatting across the active roots, the adoption root validation, six mocked Terraform tests, discovery query schema validation, and thirteen Terraform Policy fixtures. It uses Terraform 1.17.3 and tfpolicy 0.5.0. The separate Python ECS verifier tests remain available through `make test-lambda`, outside the adoption CI path.

```sh
make ci
make adoption-validate
```

`make adoption-validate` runs the same checks locally. Neither command performs live AWS/HCP discovery or runs, imports, or applies infrastructure. The existing remote badge reflects the published workflow; these local changes have not been committed or pushed. No active Make target runs Terraform apply.

## Repository map

| Location | Purpose |
| --- | --- |
| `terraform/infrastructure-adoption/` | Independent bucket adoption configuration, discovery query, tests, and validation wrapper |
| `policies/infrastructure-adoption/` | Required-tag policy and test fixtures for the dedicated demo |
| `docs/infrastructure-adoption/` | Setup, runbook, capability distinctions, validation, and rehearsal status |
| `terraform/app-platform/` | Existing ECS, Sterling bucket, and Python verification Lambda/Action scenario |
| `policies/tfpolicy/` | Existing capacity and S3 tag policies for the application-platform demo |
| `terraform/workspace-to-stacks/` | Provider-light teaching scaffold; actual cloud deployment belongs to the companion workflow |
| `mcp/terraform-mcp.example.json` | Optional official Terraform MCP Server configuration example |
| `scripts/vault-setup-demo.sh` | Mutating AWS/Vault bootstrap script; not a validation or quickstart command |

Preserve existing state, workspace ownership, and unrelated resources when adapting any example. Keep credentials, state, sensitive plans, and internal enablement material out of commits. Publishing and live infrastructure changes require their own review.
