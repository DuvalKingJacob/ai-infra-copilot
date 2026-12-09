# Live implementation plan for approval

Status: **proposed only; no setup executed**. This plan refines the existing [runbook](runbook.md). The application-platform workspace, infrastructure, state, IAM roles, policy attachments, and repository changes are outside its mutation scope.

## Challenge, solution, demo, results

Adopt an empty manually created S3 bucket into a dedicated state, expose missing tags, and enforce compliant tags before the approved apply. Demonstrate discovery, a rejected baseline plan, a compliant import/tag update, and verification. Expected result: the same bucket is managed by one workspace, with no replacement. Live rehearsal is the acceptance test; the existing 6 Terraform tests and 13 policy fixtures are local implementation evidence only.

Terraform Policy is GA. The integrated Enhanced Search with Policy experience is public preview, distinct from the locally validated Search query. See [release reconciliation](release-status.md).

## Approval scope and unresolved identifiers

The actual AWS account, HCP organization, billing organization, VCS repository/connection, and demo operator have not been selected or inspected in this planning pass. Resolve those identifiers before executing these templates. Do not infer permission to use the application account or organization from credentials present on the workstation.

| Resource | Exact proposed name/configuration |
| --- | --- |
| Region | `us-east-1` |
| S3 bucket | `iac-adoption-<APPROVED_ACCOUNT_ID>-<DEMO_ID>`; new unique demo ID, empty general-purpose bucket |
| Initial tags | `Demo=infrastructure-adoption`, `DemoId=<DEMO_ID>`, `ManagedBy=manual`; intentionally no `Environment` or `Owner` |
| Bucket security | All four public-access-block settings true; default S3 encryption; no objects, versioning, object lock, replication, or public policy |
| OIDC provider | `https://app.terraform.io`, audience `aws.workload.identity`; reuse an existing approved provider unchanged, otherwise create one after separate approval |
| IAM roles | `iac-adoption-plan-<DEMO_ID>` and `iac-adoption-apply-<DEMO_ID>`; exact workspace/run-phase trust |
| HCP project | `infrastructure-adoption-demo` |
| HCP workspace | `infrastructure-adoption-demo`; remote execution; `auto-apply=false`; no global remote-state access; no VCS-triggered runs |
| Terraform/provider | Terraform `1.17.3`; AWS `6.75.0` and existing lock file |
| Source directory | Repository `terraform/infrastructure-adoption` |
| HCP working-directory | Empty string: execute the root of a dedicated, flattened upload directory containing only the reviewed demo files |
| Policy set | `infrastructure-adoption-tags`; `kind=tfpolicy`; `global=false`; explicit attachment to this workspace only |
| Policy | Existing `required-tags.policy.hcl`; `mandatory`; create/update/no-op; delete excluded |

An HCP project isolates configuration organization, not inherited organization-wide policies or variable sets. Inspect inherited assignments before rehearsal; do not disable or change shared controls to make the demo pass. Stop on unexpected inheritance or permissions.

## AWS account and IAM proposal

Use a disposable account with no unrelated S3 buckets in the query region if possible. The list resource cannot filter by bucket name or tag in AWS provider 6.75.0. Full resource discovery in a shared account may attempt reads of unrelated buckets; do not broaden access silently. If this conflicts with the approved scope, use the exact-ID import path and omit the preview discovery segment.

The operator uses an approved short-lived AWS profile. Provisioning IAM requires permission to create the two named roles, set their trust/inline policies, tag/read them, and optionally create the OIDC provider. These bootstrap rights are not granted to Terraform's runtime roles. There is no IAM access-key creation or application-role reuse.

Proposed plan-role permission document, saved privately as `plan-permissions.json` after replacing the bucket placeholder:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DiscoverBucketNames",
      "Effect": "Allow",
      "Action": "s3:ListAllMyBuckets",
      "Resource": "*"
    },
    {
      "Sid": "InspectOnlyDemoBucket",
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket", "s3:ListBucketVersions", "s3:ListBucketMultipartUploads",
        "s3:GetBucketLocation", "s3:GetBucketTagging", "s3:GetBucketAcl",
        "s3:GetBucketCORS", "s3:GetBucketWebsite", "s3:GetBucketVersioning",
        "s3:GetAccelerateConfiguration", "s3:GetBucketRequestPayment",
        "s3:GetBucketLogging", "s3:GetLifecycleConfiguration",
        "s3:GetReplicationConfiguration", "s3:GetEncryptionConfiguration",
        "s3:GetBucketObjectLockConfiguration", "s3:GetBucketOwnershipControls",
        "s3:GetBucketPolicy", "s3:GetBucketPolicyStatus", "s3:GetBucketPublicAccessBlock"
      ],
      "Resource": "arn:aws:s3:::<DEMO_BUCKET>"
    }
  ]
}
```

This is a proposed read-permission baseline, not a live-validated least-privilege policy. AWS action names were checked against the [S3 authorization reference](https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazons3.html). Provider-specific read coverage still needs rehearsal. `ListAllMyBuckets` lists names account-wide; the other permissions target only the demo bucket and grant no object-body access.

The apply role gets the same read policy plus this statement, saved as `tag-permissions.json`:

```json
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"s3:PutBucketTagging","Resource":"arn:aws:s3:::<DEMO_BUCKET>"}]}
```

It does not receive `CreateBucket`, `DeleteBucket`, or object writes. Cleanup will require a separately approved temporary `s3:DeleteBucket` grant on that exact bucket. The setup operator additionally needs `s3:CreateBucket`, `s3:PutBucketPublicAccessBlock`, and `s3:PutBucketTagging` on the exact name. Pre-import cleanup needs `s3:DeleteBucket`. No application infrastructure permissions are part of the proposal.

Trust document `plan-trust.json` (replace identifiers); `apply-trust.json` is identical except `run_phase:apply`:

```json
{
  "Version":"2012-10-17",
  "Statement":[{
    "Effect":"Allow",
    "Principal":{"Federated":"arn:aws:iam::<APPROVED_ACCOUNT_ID>:oidc-provider/app.terraform.io"},
    "Action":"sts:AssumeRoleWithWebIdentity",
    "Condition":{"StringEquals":{
      "app.terraform.io:aud":"aws.workload.identity",
      "app.terraform.io:sub":"organization:<HCP_ORG>:project:infrastructure-adoption-demo:workspace:infrastructure-adoption-demo:run_phase:plan"
    }}
  }]
}
```

Proposed bootstrap commands, not executed:

```bash
# Only if the approved account does not already have this provider:
aws iam create-open-id-connect-provider --url https://app.terraform.io \
  --client-id-list aws.workload.identity
# Never overwrite existing roles of the same name.
aws iam create-role --role-name "iac-adoption-plan-$DEMO_ID" \
  --assume-role-policy-document file://plan-trust.json
aws iam put-role-policy --role-name "iac-adoption-plan-$DEMO_ID" \
  --policy-name demo-bucket-read --policy-document file://plan-permissions.json
aws iam create-role --role-name "iac-adoption-apply-$DEMO_ID" \
  --assume-role-policy-document file://apply-trust.json
aws iam put-role-policy --role-name "iac-adoption-apply-$DEMO_ID" \
  --policy-name demo-bucket-read --policy-document file://plan-permissions.json
aws iam put-role-policy --role-name "iac-adoption-apply-$DEMO_ID" \
  --policy-name demo-bucket-tags --policy-document file://tag-permissions.json
```

Configure workspace environment variables `TFC_AWS_PROVIDER_AUTH=true`, `TFC_AWS_PLAN_ROLE_ARN=<plan role ARN>`, `TFC_AWS_APPLY_ROLE_ARN=<apply role ARN>`, and `AWS_REGION=us-east-1`. Do not upload local AWS credentials/profile files. See [HCP dynamic credentials](https://developer.hashicorp.com/terraform/cloud-docs/dynamic-provider-credentials/aws-configuration). The plan/apply trust is documented; confirm remote query credential/run-phase behavior during preview preflight before assuming it can reuse these exact trust conditions. Do not widen the subject to a wildcard to work around a query authentication failure.

Bucket creation/tagging commands and collision checks are in [runbook steps 1–2](runbook.md). Those commands deliberately create the unmanaged baseline outside Terraform. Stop on name collisions or partial failure.

## HCP project, workspace, and policy set

These JSON:API requests can be automated after authorization. They are request specifications, not commands executed in this turn. Substitute returned IDs and approved connection values; never reuse the application workspace ID.

`POST /api/v2/organizations/<HCP_ORG>/projects`:

```json
{"data":{"type":"projects","attributes":{"name":"infrastructure-adoption-demo"}}}
```

`POST /api/v2/organizations/<HCP_ORG>/workspaces`:

```json
{
  "data":{
    "type":"workspaces",
    "attributes":{
      "name":"infrastructure-adoption-demo",
      "execution-mode":"remote",
      "auto-apply":false,
      "terraform-version":"1.17.3",
      "working-directory":"",
      "global-remote-state":false
    },
    "relationships":{"project":{"data":{"type":"projects","id":"<NEW_PROJECT_ID>"}}}
  }
}
```

Workspace Terraform variables: `aws_account_id`, `aws_region`, `bucket_name`, `demo_id`, `owner="platform-demo"`, `compliant_tags=false` initially, and `import_existing=true`. Store Boolean values with HCL enabled. Use one variable source; do not also pass conflicting tfvars. Environment variables use category `env`; Terraform variables use `terraform`.

For each variable, `POST /api/v2/workspaces/<NEW_WORKSPACE_ID>/vars` with this shape:

```json
{"data":{"type":"vars","attributes":{"key":"compliant_tags","value":"false","category":"terraform","hcl":true,"sensitive":false}}}
```

After a separately approved reviewed commit/push makes the policy revision available, create `POST /api/v2/organizations/<HCP_ORG>/policy-sets`:

```json
{
  "data":{
    "type":"policy-sets",
    "attributes":{
      "name":"infrastructure-adoption-tags",
      "description":"Required tags for the isolated adoption demonstration",
      "kind":"tfpolicy",
      "global":false,
      "policies-path":"policies/infrastructure-adoption",
      "vcs-repo":{
        "identifier":"<APPROVED_REPOSITORY_OWNER/REPOSITORY>",
        "branch":"<REVIEWED_DEMO_BRANCH>",
        "oauth-token-id":"<APPROVED_VCS_CONNECTION_ID>"
      }
    },
    "relationships":{
      "workspaces":{"data":[{"type":"workspaces","id":"<NEW_WORKSPACE_ID>"}]}
    }
  }
}
```

Use the appropriate connection field for the actual approved VCS integration; the example specifies an OAuth connection. The mandatory rule is in the policy file, not a Sentinel-style manifest. Confirm the policy version finished ingesting, targets only this workspace, and loaded `required_adoption_tags` before starting any runs. Do not connect this workspace to VCS run triggers.

API references: [projects](https://developer.hashicorp.com/terraform/cloud-docs/api-docs/projects), [workspaces](https://developer.hashicorp.com/terraform/cloud-docs/api-docs/workspaces), [variables](https://developer.hashicorp.com/terraform/cloud-docs/api-docs/workspace-variables), [policy sets](https://developer.hashicorp.com/terraform/cloud-docs/api-docs/policy-sets). No API payload has been submitted or server-validated.

## Reviewed upload directory and query

After approval, stage outside the repository to avoid uploading unrelated uncommitted files. From repository root:

```bash
DEMO_STAGE=$(mktemp -d /tmp/iac-adoption-live.XXXXXX)
for file in terraform.tf providers.tf variables.tf locals.tf main.tf imports.tf outputs.tf .terraform.lock.hcl; do
  cp "terraform/infrastructure-adoption/$file" "$DEMO_STAGE/$file"
done
cp terraform/infrastructure-adoption/discovery/main.tfquery.hcl "$DEMO_STAGE/main.tfquery.hcl"
cp terraform/infrastructure-adoption/cloud.tf.example "$DEMO_STAGE/cloud.tf"
# Edit only cloud.tf's organization placeholder to the approved HCP organization.
# Review all staged files, then authenticate and initialize after approval:
terraform -chdir="$DEMO_STAGE" init
```

HCP working-directory remains empty because this is a flattened, isolated upload. The repository source remains `terraform/infrastructure-adoption`. Do not set the HCP working-directory to the repository subpath for this staged workflow. Do not copy any state, real tfvars, `.terraform` directory, `.env`, or private notes.

The exact query is the existing `discovery/main.tfquery.hcl`: AWS 6.75.0, approved account restriction, us-east-1, `list "aws_s3_bucket" "candidate"`, `limit=20`, `include_resource=true`. Run after approval:

```bash
terraform -chdir="$DEMO_STAGE" query \
  -var="aws_account_id=$DEMO_ACCOUNT_ID" -var=aws_region=us-east-1
```

The attached policy set is the policy source; no additional `-policies` flag is needed. Require Search policy evaluation enabled for the organization. Expected: the exact demo bucket appears, its generated input contains the baseline tags, and query findings report the missing Environment/Owner and manual ManagedBy. Unknown/error/N/A are not passing compliance results. The HCP unmanaged indicator is context within HCP, not proof that no external state owns the bucket.

If using the HCP UI instead, open the dedicated workspace's Search & Import, choose S3, retain **Generate starter configuration** and **Evaluate against workspace policies**, and review the result. This UI creates its own provider configuration and uses the catalog provider version; it does not inherit the local lock file or account allowlist. Therefore the code-driven query above is the preferred reproducible path. UI catalog/version drift must be recorded if shown.

Preview query results are informational even for `mandatory` rules. They do not block selection/import. The subsequent plan/apply enforcement is the gate. No full estate-compliance claim is warranted. If preview access is unavailable, explicitly use ordinary Search plus plan-time policy enforcement; do not simulate the preview badge as a live result.

## Exact expected adoption changes

This is the intended plan, not an executed plan:

| Stage | Expected state/infrastructure action | Acceptance condition |
| --- | --- | --- |
| Baseline plan, `compliant_tags=false` | Import 1 bucket; 0 create, 0 update, 0 destroy if curated baseline matches provider reads | Mandatory policy fails; no apply |
| Corrected plan, `compliant_tags=true` | Import 1 bucket and update its tags in place; 0 create, 0 destroy | Add Environment=demo and Owner=platform-demo; change ManagedBy manual → Terraform; retain Demo and DemoId |
| Approved apply | Record `aws_s3_bucket.adopted` in this workspace state and update bucket tags | Same bucket identity; no object, ACL, encryption, or public-access changes |
| Verification plan | No changes | State has exactly the one bucket; AWS tags match |

Request authorization for each remote operation. Use `terraform -chdir="$DEMO_STAGE" plan` for the baseline. Update only this workspace's `compliant_tags` variable to true, then plan again. After approval, `terraform -chdir="$DEMO_STAGE" apply` produces the final actionable run; inspect its plan and policies before manually confirming. A speculative plan is not itself an applyable run. Never use `-auto-approve` or an API apply call without explicit approval. If any extra action appears, stop and revise the proposal.

## Verification, reset, cleanup

Use [runbook steps 5–6](runbook.md) against the staged directory/owning HCP workspace. Verify state contains only the adopted address; read tags using `--expected-bucket-owner`; verify public-access blocking and a no-change plan. Record query/run IDs and policy evidence privately.

Before import, delete only the confirmed empty manually created bucket after approval. After import, separately approve adding temporary `s3:DeleteBucket` permission to the apply role, setting `prevent_destroy=false` in the staged configuration and workspace `import_existing=false`, then reviewing a destroy plan and manually approving exactly one deletion. Preserve `force_destroy=false`; no object deletion permission is granted. Verify empty state and bucket absence under valid credentials. Restore the two configuration guards for the next rehearsal and choose a fresh demo ID.

Retirement: detach/delete only this policy set, delete the empty dedicated workspace/project, remove the two named roles and their inline policies, and delete the OIDC provider only if this setup created it and no other consumer uses it. Shared OIDC providers are never deleted. Review charges and billing separately; deleting a workspace does not cancel Standard. HCP deletion steps are human-operated for this plan. No cleanup is authorized now.

## Automation versus interaction

| Step | Can be automated? | Interaction needed for this plan |
| --- | --- | --- |
| AWS identity checks, empty bucket setup, roles/policies, verification | AWS CLI/API after approval | AWS SSO/MFA if session expired; approver selects account and permission scope |
| HCP project/workspace/variables | HCP API or supported MCP tools | Authentication if unavailable; no inherent UI-only creation requirement |
| Policy set and exact workspace attachment | HCP API after a VCS connection exists | First-time VCS OAuth/GitHub authorization normally requires browser consent; policy ingestion must be inspected |
| Standard trial/billing activation | Do not automate billing decisions here | Organization owner reviews HCP UI, credits/expiry, plan, payment method, regional eligibility |
| Search with Policy preview availability | Check entitlement/enablement | UI/admin/support if not enabled; do not invent an activation API |
| Discovery and plans | Terraform CLI/API | UI is optional for execution, useful for demonstration and evidence |
| Apply | API/CLI technically support it | Human manual confirmation is required by this proposal; auto-apply remains off |
| Reset/destroy | Technically automatable | Separate approval for deletion and temporary permissions; HCP teardown performed by a human |

## Estimated cost, USD

Assumptions: one empty bucket, no objects/data transfer, no KMS CMK, no EC2/ECS/RDS/network resources, existing workstation, one Terraform-managed resource, a short rehearsal. These are estimates, not measured charges.

- S3 storage: zero object bytes. Request charges remain. For budgeting, 1,000 PUT/LIST-class requests at $0.005/1,000 plus 1,000 GET-class requests at $0.0004/1,000 is about **$0.0054**, excluding other request categories. Allow **$0.10 per short rehearsal** as a planning allowance, not a cap. Account-wide discovery and repeated retries change the count. [S3 pricing](https://aws.amazon.com/s3/pricing/).
- HCP Standard public rate: **$0.00064 per managed-resource-hour**. One resource for 4 billed hours ≈ **$0.00256**; 24 hours ≈ **$0.01536**; 730 hours ≈ **$0.4672**. Whole-hour/peak resource accounting and the actual organization contract apply. [HashiCorp pricing](https://www.hashicorp.com/en/pricing).
- Estimated incremental bucket/HCP consumption for the short rehearsal is comfortably below $0.10 under those assumptions. It is not a quote for an organization-wide Standard upgrade: changing an existing organization plan can price all its managed resources. Use an approved isolated billing scope and review its complete estimate.
- AWS organization logging/security-service charges, AI-client subscription/usage, tax, and unrelated resources are excluded. HCP credits do not pay AWS bills. Trial eligibility and the CE-only alternative are in [HCP setup](hcp-setup.md).

## Final approval checklist

Review the actual account/organization IDs and VCS connection, unique demo ID/bucket, IAM documents, OIDC ownership, inherited controls, Standard credit/contract impact, preview enablement and query credentials. Approve setup separately from remote queries/runs, adoption apply, and teardown. No repository commit/push is implied by setup approval. The unchanged local Terraform/policy files and prior validation logs remain the implementation baseline.
