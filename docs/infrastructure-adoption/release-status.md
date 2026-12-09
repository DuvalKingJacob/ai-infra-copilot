# Terraform Policy release-status reconciliation

Reviewed 2026-12-08. Correction: **Terraform Policy is generally available**, announced at HashiConf at IBM TechXchange 2026. The previous demo documentation's blanket beta designation was incorrect.

## Product and capability distinctions

| Surface | Verified status / interpretation | Official evidence |
| --- | --- | --- |
| Terraform Policy in HCP Terraform | GA; changelog entry dated **2026-10-27** explicitly covers workspaces and Stacks | [HCP Terraform changelog](https://developer.hashicorp.com/terraform/cloud-docs/changelog#2026-10-27) |
| TechXchange announcement | Lists Terraform Policy as GA and Enhanced Search with Terraform Policy separately as public preview | [Infrastructure lifecycle management announcement](https://www.hashicorp.com/en/blog/terraform-advances-infrastructure-lifecycle-management-for-the-agentic-era) |
| Terraform CLI policy integration | Terraform 1.17.0 release says policy is GA and removes experimental-build requirements for `-policies` on plan/apply/query | [Terraform 1.17.0 release](https://github.com/hashicorp/terraform/releases/tag/v1.17.0) |
| Enhanced Search with Terraform Policy | Public preview in launch messaging; query-policy documentation explicitly says beta. Do not label the whole integrated experience GA because the framework is GA | [Evaluate policy on queried resources](https://developer.hashicorp.com/terraform/cli/import/evaluate-policy) |
| Query-time evaluation | Informational, even for mandatory policies. Not the plan/apply enforcement gate. Requires full resource configuration and appropriate HCP enablement | [Search and import](https://developer.hashicorp.com/terraform/cloud-docs/workspaces/import) |
| Prewritten policies | HCP changelog records GA on 2026-10-27; separately from the framework, the custom rule here is not a prewritten policy | [HCP changelog](https://developer.hashicorp.com/terraform/cloud-docs/changelog#2026-10-27) |
| tfpolicy executable | Separately versioned local validator/test runner, tested here at 0.5.0. Its 0.x number is not evidence that Terraform Policy is beta; no separate CLI GA-date claim is made | [CLI installation](https://developer.hashicorp.com/terraform/policy/install), [release index](https://releases.hashicorp.com/tfpolicy/) |

GA of the framework is not a guarantee that every new function, integration, provider resource, or evaluation stage is supported by every CLI/runtime version. The demo's create/update/no-op fixtures were verified on tfpolicy 0.5.0; the HCP runtime and its enforcement remain acceptance-test items. Apply-time evaluation of values only known after provisioning cannot be narrated as prevention before provisioning. This rule uses explicit tags intended to be known at plan time.

## Official-source conflicts and historical ambiguity

1. The earlier retrieval of the framework definition page showed a blanket beta banner. The current [canonical page](https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement/define-policies/terraform-policy) fetched in this review no longer contains it. The older `/workspaces/policy-enforcement/...` route previously yielded beta-labeled content. This is an observed retrieval discrepancy; we cannot establish whether it was a stale cache, route variant, or intervening edit. It is not evidence against the explicit GA changelog.
2. The [introductory blog](https://www.hashicorp.com/en/blog/introducing-tfpolicy-a-declarative-policy-workflow-built-for-terraform) still displays July 16, 2026 while its current body says GA. The changelog identifies July 16 as beta and October 27 as GA. Use the dated changelog for chronology; do not claim July GA based on an updated article body.
3. The [installation page](https://developer.hashicorp.com/terraform/policy/install) says Terraform >=1.16, while [VCS setup](https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement/manage-policy-sets/vcs/terraform-policy-vcs) and query-policy requirements specify >=1.17. Keep the tested 1.17.3 baseline; do not silently collapse these minima into a universal support statement.
4. Terraform 1.17's broad GA wording includes query flag availability, while the integrated search-policy documentation retains beta and the launch announcement says public preview. Describe the flag/runtime and HCP search experience separately; available CLI syntax is not proof that the complete HCP workflow is GA.

## Narration

“Terraform Policy is generally available. We're using it to govern the adoption plan in a dedicated HCP Terraform workspace. Enhanced Search with Terraform Policy is a separate public-preview experience: it shows policy findings while we discover resources. Those findings inform our review; plan and apply enforcement remain the control point.”

The existing local query demonstrates Terraform Search configuration and the tests demonstrate policy logic independently. They do not yet prove the integrated Enhanced Search with Policy experience. Do not describe that integration as locally completed or live-validated. No internal launch or field materials were copied into the repository for this correction.
