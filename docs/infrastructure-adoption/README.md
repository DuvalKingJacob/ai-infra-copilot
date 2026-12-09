# Dedicated infrastructure adoption demo

## Challenge

An empty S3 bucket was created manually for a temporary project. Its ownership and environment tags are missing, and no Terraform state owns it. The platform team needs to adopt it without recreating it, then establish a reviewable governance workflow.

## Solution

**Define:** discover candidates, select the exact disposable bucket, and review a declarative import into a dedicated Terraform root. **Consume:** use a repeatable configuration with explicit ownership tags. **Scale:** optionally run the same configuration in HCP Terraform with workspace-scoped policies, review, and run history.

The files reuse the repository's S3 adoption idea, but introduce no shared state, remote-state data sources, application modules, ECS changes, or existing application bucket targets. All examples use disposable names. No internal field material is needed for this demo.

## Demo

1. Run the [local validation](validation.md): mock the provider and test policy fixtures.
2. After live setup approval, follow the [runbook](runbook.md) to create an empty manual bucket and discover it.
3. Review the noncompliant import-only plan. In HCP, demonstrate that mandatory tagging policy blocks progression.
4. Add the required tags, review import plus an in-place tag update, and request explicit approval to apply.
5. Verify state ownership, AWS tags, and a no-change follow-up plan; reset using the runbook.

The AI client may explain files and propose edits. It does not grant AWS or HCP access, approve imports, or override policies. Suggested prompt for either Codex or IBM Bob:

> Inspect terraform/infrastructure-adoption and policies/infrastructure-adoption. Explain the plan and any policy failures. Use the installed Terraform skills and public provider documentation. Preserve existing work. Do not create resources, alter state, invoke remote runs, attach policy sets, or apply anything without my explicit approval.

## Results

Expected live result: the same bucket remains in place, gains ownership tags, and is managed by exactly one Terraform state. The HCP branch additionally demonstrates a rejected noncompliant run and a reviewed compliant run. These are acceptance criteria, not achieved live results. [Validation evidence](validation.md) distinguishes what actually ran from what still needs rehearsal.

## Capability boundaries

| Component | Role in this demo | Availability / limits |
| --- | --- | --- |
| Terraform CE | Provider-based Search, generated configuration, declarative import, plan/apply, local state, mocked tests | Released CLI features; Search requires >=1.14 and provider list support. No HCP subscription required for this path. |
| HCP Terraform | Optional remote execution/state, workspace permissions, run history, centralized policy attachment | Managed service; edition and organization entitlements matter. The dedicated workspace is separate from all application workspaces. |
| Terraform Policy | HCL governance and HCP enforcement | **GA**; HCP changelog records 2026-10-27 for workspaces and Stacks. Use Terraform >=1.17 for this demo. |
| Enhanced Search with Terraform Policy | Policy evaluation of discovered resources before adoption | **Public preview** in the launch announcement; query-policy docs use **beta**. Informational results do not replace plan/apply enforcement. The current local query has not exercised this integration. |
| tfpolicy CLI | Local policy validation and fixture testing | Separate versioned tool; validated here at 0.5.0. A 0.x version does not establish beta status for the framework. Local tests alone do not enforce CE applies. |
| Terraform MCP server | Optional Registry documentation and authorized HCP tool access | Tool access depends on server, client, credentials, and permissions. Public Registry lookup and authenticated HCP project creation were exercised; workspace and policy setup used the HCP API. MCP is not the resource-discovery engine or an approval system. |
| Terraform Agent Skills | Authoring, search/import, style, and test guidance for a compatible assistant | Instructions consumed by the AI client; not an execution service, policy engine, or credential broker. |
| Terraform Enterprise | Separate self-managed product | Not deployed or validated here. Do not transfer HCP edition, trial, or policy-version claims to TFE without checking its release documentation. |

No roadmap functionality is required. The HCP Terraform agents that execute runs are distinct from AI agents and Agent Skills. Client-specific skill loading and MCP installation are outside the portable CLI workflow and were not tested in IBM Bob.

## Public references

Product behavior checked 2026-12-08:

- [Terraform Search and bulk import](https://developer.hashicorp.com/terraform/language/import/bulk)
- [Terraform tests and mocks](https://developer.hashicorp.com/terraform/language/tests/mocking)
- [AWS provider S3 bucket](https://registry.terraform.io/providers/hashicorp/aws/6.75.0/docs/resources/s3_bucket)
- [Terraform Policy framework documentation](https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement/define-policies/terraform-policy)
- [Terraform Policy VCS setup](https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement/manage-policy-sets/vcs/terraform-policy-vcs)
- [Terraform MCP server](https://developer.hashicorp.com/terraform/mcp-server)

The installed provider schema was inspected: `aws_s3_bucket` list resources accept `region` only. Discovery therefore cannot claim a server-side tag or name filter. This demo is a bounded account/region rehearsal, not a complete estate inventory or security audit.

## Release status and live review

Read the [release-status reconciliation](release-status.md) for the GA correction, capability distinctions, and conflicting official-source history. The [live implementation plan](live-implementation-plan.md) records the setup design. The dedicated HCP project, workspace, variables, policy set, AWS OIDC roles, and intentionally noncompliant disposable bucket are now prepared. Workspace dynamic credentials, live discovery, policy evaluation, and plan rehearsal remain pending. See [rehearsal status](live-rehearsal-status.md) for completed operations, authorization boundaries, and remaining work.
