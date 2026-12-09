# Live rehearsal handoff

Updated December 9, 2026 (America/New_York); live setup from December 8-9.

## Completed and verified

- HCP organization: Vearadyn.
- Dedicated project: infrastructure-adoption-demo (`prj-LvtUqK26iAeE13mP`).
- Dedicated workspace: infrastructure-adoption-demo (`ws-3BvjrdQrrNC62v8w`).
- Workspace readback confirmed Terraform 1.17.3, remote execution, auto-apply false, global-remote-state false, queue-all-runs false, empty working directory, no VCS connection, zero resources.
- Seven Terraform variables created: aws_account_id=009365819213, aws_region=us-east-1, bucket_name=iac-adoption-009365819213-20261208-01, demo_id=20261208-01, owner=platform-demo, compliant_tags=false (HCL), import_existing=true (HCL).
- Dedicated policy set: infrastructure-adoption-tags (`polset-UvxMrnRbN5XHxdvW`), kind=tfpolicy, global=false, overridable=false, versioned=true, attached only to the dedicated workspace. No project attachment.
- Uploaded the existing required-tags.policy.hcl alone through the documented policy-set-version API; upload returned HTTP 200. Version `polsetver-rH9hnLx6NYRwoVBj` reached ready and is the current version. No commit or push was needed. This replaces the proposal's VCS delivery mechanism without changing the policy itself.
- AWS identity verified as account `009365819213`, IAM user `jacob.plicque@ibm.com`, in `us-east-1`. The existing `app.terraform.io` OIDC provider was read and confirmed; it was not changed.
- Created scoped plan and apply roles `iac-adoption-plan-20261208-01` and `iac-adoption-apply-20261208-01` for the dedicated workspace. Trust conditions separate plan and apply phases. The plan role is read-only for the named bucket; the apply role adds only the bucket-tagging permission needed by this demo.
- Created the empty disposable bucket `iac-adoption-009365819213-20261208-01` in `us-east-1`; all four S3 public-access-block settings are enabled. Initial tags are `Demo=infrastructure-adoption`, `DemoId=20261208-01`, and `ManagedBy=manual`; the intentional `Environment` and `Owner` tagging violation remains.
- Policy ingestion is verified; policy enforcement on an actual discovery or plan is not yet tested.

## Remaining

1. Add workspace dynamic-credential environment variables for the two roles.
2. Stage the documented Terraform files and discovery query, then execute discovery in the dedicated workspace.
3. Record Search-time policy behavior. The earlier existing-workspace UI inspection did not show policy-evaluation controls and used catalog AWS provider 6.72.0 versus our pinned 6.75.0. That observation does not establish behavior in the new configured workspace.
4. Run baseline and corrected speculative plans, inspect policy outcomes and exact resource changes. Adoption apply remains pending user review.

## Authorization and execution boundary

The user authorized the agreed setup and discovery/plan rehearsals. The user later explicitly authorized committing and pushing the accumulated repository changes. Adoption apply and changes to existing application infrastructure remain excluded. Setup changes are limited to the dedicated roles, disposable bucket, and dedicated HCP workspace/policy resources described here.

No discovery queries, Terraform runs, adoption apply, or cleanup have been executed. Existing application workspaces and infrastructure were not modified. Repository publication is being completed separately from the live adoption rehearsal.

## Evidence

Local receipts and exact API payloads are in `/tmp/adoption-stage2-review/`: verified-workspace.json, verified-policy-set.json, project.json, workspace.json, variables.json, policy-set-request.json, and created resource ID files. Temporary files may be removed by OS cleanup. Creation scripts are `/tmp/adoption-stage2-execute.py` and `/tmp/adoption-policy-setup.py`; do not rerun creation blindly. Use the IDs above to inspect or resume the existing resources.

Workspace: https://app.terraform.io/app/Vearadyn/workspaces/infrastructure-adoption-demo

## README accuracy and navigation pass: completed

Completed with the repository cleanup; see [scope audit](../repository-scope-audit.md). Original review checklist:

- Add the infrastructure-adoption workflow to the main README, with prerequisites, runbook links, and the verified setup versus pending rehearsal status.
- Organize entry points with a concise Choose a demo table: fixture review, infrastructure adoption, TechXchange drift/verification, and Stacks companion.
- Correct the fastest real Terraform path: AWS credentials alone are insufficient; the app-platform defaults include placeholder VPC/subnet IDs.
- Remove the inaccurate claim that the current risky overrides propose internet-facing load balancing. They reduce desired capacity and remove required tags; the root has no load-balancer resource.
- Distinguish the Node reviewer's own checks from actual Terraform Policy execution and HCP enforcement results.
- State that make ci does not currently run the adoption Terraform tests or policy fixtures. Do not expand CI implementation scope as part of the README edit.
- Update the adoption README's stale statements that no setup was authorized/executed and private HCP access was unverified. Project creation through MCP and workspace/policy setup through the API succeeded; actual discovery and plan-time enforcement remain pending.
- Preserve existing README changes and keep detailed narratives in their current walkthroughs. Verify local links and command descriptions after editing.

These findings were reviewed against README.md, docs/infrastructure-adoption/README.md, Makefile, .github/workflows/ci.yml, the app-platform configuration, and the Node plan reviewer. The subsequent cleanup updated both READMEs, deleted the summer Node/auth prototype, and replaced its active Make/CI dependencies with Terraform formatting and Python verifier tests. Local make ci passed all 21 verifier tests and formatting. No cloud changes were made during this cleanup.
