# Repository scope audit

Updated December 9, 2026 after retiring the separate credential-service demo from the repository.

## Decision

The active repository supports Terraform infrastructure adoption and Day 2 governance demonstrations. The summer application experiment is no longer needed. At the author's direction, it was deleted rather than archived.

The infrastructure-adoption wrapper contains no Node calls. The app-platform infrastructure and standalone verification Action use Terraform, AWS, and a Python Lambda. The retired Node gateway was a separate fixture simulation with an optional tfctl adapter; it was not the official Terraform MCP Server. Its agent used keyword classification and scripted responses, while its plan reviewer implemented JavaScript checks rather than running Terraform Policy.

## Keep

| Asset | Reason and boundary |
| --- | --- |
| `terraform/infrastructure-adoption/`, `policies/infrastructure-adoption/`, adoption docs | Primary reusable discovery/import/tag-governance demo. Local tests and hosted setup are evidenced separately from the pending live rehearsal. |
| `terraform/app-platform/`, `policies/tfpolicy/` | Existing infrastructure and historical TechXchange demonstration. Preserve its state ownership, import target, and environment-specific setup. |
| Python ECS verifier and 21 unit tests | Implements the actual standalone Action verification; checks service convergence, not HTTP application health. |
| `docs/techxchange-walkthrough.md`, `docs/techxchange-evidence.md`, `docs/ecs-health-verification.md` | Terraform drift, policy, and ECS verification narratives; historical run evidence is labeled and does not claim current health or credentials. |
| `mcp/terraform-mcp.example.json` | Optional official server configuration independent of the deleted gateway. Its pinned server image/client compatibility was not revalidated in this audit. |
| `terraform/workspace-to-stacks/` and Stacks companion guidance | Useful separate learning asset; modules use terraform_data, not real VPC/EKS provisioning. |
| `terraform/prod-network/` | Standalone Terraform scenario retained for now. It is not needed for Thursday's adoption demo; assess separately before removing configuration whose use/state ownership has not been established. |
| Existing ignored live plan artifacts | Left untouched. They may contain sensitive metadata and must not be published. |

## Removed

- All 17 `src/*.mjs` application modules: plan/drift reports, embedding/retrieval, deterministic agent, simulated tool gateway, local/SpiceDB authorization, and tfctl context wrapper.
- `data/` synthetic documents, users, tool definitions, plan fixtures, and drift events.
- `demo/index.html` browser simulation.
- `spicedb/` schema/relationships/README and the dedicated `docker-compose.yml`.
- Root `package.json`; unused embedding, future application OIDC, and SpiceDB settings from `.env.example`. The optional MCP connection examples remain.
- Three tracked fixture-generated reports in `outputs/`. Existing ignored live reports/plans were preserved.
- Fifteen documents dedicated to the prototype: agent-workflow, architecture-overview, architecture-review-2026-07-07, blog-draft-ai-agents-authorization, demo-script, demo-paths, demo-walkthrough, local-validation-runbook, production-milestones, reference-architecture-positioning, terraform-ai-learning-roadmap, terraform-plan-review, tfctl-hcp-terraform-bridge, video-demo-runbook, and ai-repo-backlog.
- Node/npm, embedding API, and SpiceDB prerequisites from the primary workflow.
- Old Make targets for fixture reports, simulated agent/tool/auth checks, SpiceDB startup, and Terraform-plan-to-Node-report pipelines.
- Node installation and the unused Sentinel installation from GitHub Actions.
- Retired credential-service bootstrap script and long-form setup plan; the cluster was removed and this capability is not part of the current demos.

## Active checks

- `make validate`: Terraform formatting across the active Terraform directory.
- `make test-lambda`: isolated Python verification tests.
- `make ci`: Terraform formatting plus the adoption validation wrapper; no live AWS/HCP calls.
- `make test-lambda`: the separate Python verifier unit tests; not required for the adoption demo.
- `make adoption-validate`: existing clean-copy mocked Terraform and policy validation wrapper, separate from CI. Provider/schema downloads can require network access.

The workflow installs Terraform 1.17.3 and tfpolicy 0.5.0, verifies the downloaded tfpolicy archive against HashiCorp published SHA256SUMS, then runs formatting, mocked Terraform tests, query-schema validation, and policy fixtures. The separate Lambda tests remain local. Earlier six mocked Terraform and thirteen policy test results are recorded in validation.md; no new workflow run has been started.

## Documentation and remaining scope

The main README now distinguishes actual hosted setup, pending rehearsal, historical execution evidence, and the Stacks scaffold. It no longer offers the environment-specific app-platform root as a turnkey safe-default quickstart, attributes JavaScript findings to Terraform Policy, or lists the retired credential-service demo as an active workflow.

The adoption README now reflects successful authenticated HCP project creation and API workspace/policy setup. The policy was delivered through a versioned API upload, not a Git commit/push.

Mixed historical drift and run-control guides remain because they contain useful Terraform material. Their retired prototype commands are explicitly marked as historical and commented where shown in shell examples; these guides are not the current adoption runbook. Consolidating those older narratives is a later editorial task, not a prerequisite for the live rehearsal.

No Terraform resources, policies, state, live workspaces, or credentials were deleted by this cleanup. The dedicated HCP workspace/policy set and demo AWS roles/bucket have since been prepared; live discovery and plan rehearsal remain the next priority recorded in the live handoff.
