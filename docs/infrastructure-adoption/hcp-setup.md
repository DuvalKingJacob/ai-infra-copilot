# Proposed HCP setup and learning paths

Nothing in this procedure has been provisioned. It is the proposed live environment for review.

## Standard trial credit eligibility

The public pricing page advertises a $500 HCP trial credit for Standard. Eligibility depends on the billing organization and activation flow; a new Terraform workspace does not issue new credits. Confirm these items with the organization owner before rehearsal:

- An HCP account and an HCP organization with available, unexpired trial credits. New HCP organizations receive $500; the published expiry is six months. Credits are shared across HCP services, not reserved for this demo.
- Owner permissions in HCP Terraform and appropriate access to the HCP billing organization. Link/authenticate the HCP account during **Settings > Plan & Billing > Edit plan**, select the intended HCP billing organization, and choose Standard through the offered Trial/PAYG flow.
- Confirm Standard is actually offered and active, the credit balance/expiry, and Terraform Policy availability in that organization. Previously consumed or expired credits are not replenished by this demo. Contract/Flex organizations have different billing treatment.
- The PAYG activation documentation lists a valid payment method as a requirement. General HCP trial documentation permits trial status without a card; do not promise a card-free Standard activation. Review the actual activation screen with the billing owner and stop if the expected trial option is absent.
- HCP Europe does not support the documented PAYG path. Confirm regional/contract terms separately.

Credits apply to HCP usage, not the AWS bucket or AI-client charges. With a payment method, usage can become billable after credits; without one, exhausted credits can terminate HCP services. No billing changes are authorized by the local demo implementation.

Sources: [HCP billing and trial terms](https://developer.hashicorp.com/hcp/docs/hcp/admin/billing), [PAYG activation requirements](https://developer.hashicorp.com/terraform/cloud-docs/overview/activate-paygo), [public pricing](https://www.hashicorp.com/en/pricing). Checked 2026-12-08; account-specific eligibility has not been inspected.

## Proposed live environment

| Setting | Proposal |
| --- | --- |
| AWS | One approved disposable account, us-east-1, one empty `iac-adoption-<account>-<demo-id>` bucket |
| HCP project | Dedicated `infrastructure-adoption-demo` project |
| HCP workspace | `infrastructure-adoption-demo`, remote execution, auto-apply disabled |
| Terraform | Pin 1.17.3 for the rehearsal |
| Configuration | Only `terraform/infrastructure-adoption`; exclude discovery artifacts and local variables |
| Policy set | Terraform Policy framework, VCS path `policies/infrastructure-adoption`, attached only to this workspace |
| Variables | `aws_account_id`, `aws_region`, `bucket_name`, `demo_id`, `owner`, `compliant_tags`; retain `import_existing=true` |
| Credentials | Prefer HCP AWS dynamic credentials scoped to the dedicated workspace and bucket; use distinct plan/apply roles |

Terraform Policy VCS setup currently specifies >=1.17, while its installation page says >=1.16. This proposal uses the stricter minimum. Terraform Policy is GA, recorded in the HCP changelog on 2026-10-27. Enhanced Search with Policy is separately public preview. The earlier blanket beta designation was incorrect; see [release-status reconciliation](release-status.md). See [VCS prerequisites](https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement/manage-policy-sets/vcs/terraform-policy-vcs) and [CLI prerequisites](https://developer.hashicorp.com/terraform/policy/install).

Before approval, review the actual AWS account, IAM role/trust policy, region, HCP organization, credit balance, project/workspace names, policy scope, and final configuration. For S3 import, the plan role needs STS identity and the S3 read operations used by the provider to inspect the bucket (including tags and bucket configuration). Discovery may require account-level bucket listing. The apply role also needs tag updates; setup and deletion permissions belong to the separate rehearsal operator. Exact IAM policies must be checked against the pinned provider and rehearsed before presentation; broad administrator credentials are not a prerequisite.

## Activation after separate approval

1. Create the project/workspace and configure scoped credentials. Turn off auto-apply. Do not attach this policy globally.
2. After a reviewed commit/push is separately approved, connect the policy set to that reviewed revision and its dedicated policies path. Attach only to this workspace. Confirm mandatory enforcement.
3. For CLI-driven runs, copy `cloud.tf.example` to ignored `cloud.tf`, set the approved organization, and authenticate. **Do not migrate an existing local adoption state into HCP casually:** choose one execution path before import. If CE already owns the bucket, use a separately reviewed state migration or complete CE teardown first.
4. With empty local state, initialize the cloud connection only after approval. Configure the same demo variables in HCP or provide the reviewed local variable file for CLI runs. Avoid conflicting variable sources.
5. Every `terraform plan` against remote execution starts a remote run. Request approval first. Demonstrate `compliant_tags=false` to get the policy failure, then `true` to obtain a compliant plan. Do not apply the failing run.
6. Confirm import count and addresses in the run, policy status, and lack of unintended actions. Apply requires a separate explicit approval. Preserve the run URL as private evidence.

The [subscription table](https://developer.hashicorp.com/terraform/cloud-docs/overview) lists policy enforcement for Standard/Premium, although introductory prose also mentions it for Free. Use confirmed organization entitlements; do not promise Free enforcement based on that inconsistent prose.

## CE-only learning path

No HCP account, credit, workspace, policy attachment, or MCP is needed for the mocked local tests. Run the Terraform tests and optionally tfpolicy fixture tests. This teaches the configuration and policy logic without provisioning anything.

For a live CE rehearsal, use the runbook with local state and an approved disposable AWS account. Discover, review the declarative import, approve apply, and verify tags/state. Show the policy fixture failures separately: CE does **not** acquire a centralized policy gate merely because `.policy.hcl` files exist. There is no remote run history, workspace permission demonstration, or HCP trial requirement in this branch.

For the specific proposed resources, IAM scope, API payloads, search workflow, automation boundaries, and cost estimate, use the [live implementation plan](live-implementation-plan.md). Its explicit staging/upload settings refine the general activation guidance above.
