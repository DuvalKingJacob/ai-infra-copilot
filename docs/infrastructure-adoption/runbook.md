# Setup, demonstrate, reset

All commands below are proposed live steps, **not executed implementation results**. Each cloud mutation, state change, HCP setup action, and remote run requires explicit approval. Run local mocked validation first. Choose CE or HCP before importing; never let two states manage the bucket.

## Prerequisites

- Terraform 1.17.3 and AWS provider 6.75.0; tfpolicy 0.5.0 for fixture tests.
- AWS CLI v2, jq, Bash, and approved credentials for a disposable AWS account.
- One empty general-purpose S3 bucket, no customer objects, versioning, object lock, replication, or application dependencies. Use us-east-1 for the commands below.
- An operator authorized to create/tag the bucket, set public-access blocking, and delete the empty bucket. Adoption roles need the read/tag permissions described in [HCP setup](hcp-setup.md).
- Optional HCP environment and policy set, separately approved as described in [HCP setup](hcp-setup.md).

## 1. Establish exact scope

Run from the repository root in Bash. Supply actual approved values; placeholders must not be used literally:

```bash
export AWS_PROFILE=YOUR_APPROVED_DISPOSABLE_PROFILE
export AWS_REGION=us-east-1
export AWS_DEFAULT_REGION="$AWS_REGION"
export DEMO_ACCOUNT_ID=YOUR_APPROVED_12_DIGIT_ACCOUNT
export DEMO_ID=rehearsal01
export DEMO_BUCKET="iac-adoption-${DEMO_ACCOUNT_ID}-${DEMO_ID}"
[[ "$DEMO_ACCOUNT_ID" =~ ^[0-9]{12}$ ]] || exit 1
[[ "$DEMO_ID" =~ ^[a-z0-9-]{3,32}$ ]] || exit 1
[[ "$(aws sts get-caller-identity --query Account --output text)" == "$DEMO_ACCOUNT_ID" ]] || exit 1
```

Confirm bucket name, account, and region with the approver. Use a new demo ID for each rehearsal. If the name already exists, stop and choose a new name; do not take over or retag an existing bucket. The unique name and account checks reduce mistakes but are not proof of ownership.

## 2. Create the disposable unmanaged baseline (approval required)

```bash
# Refuse an already-owned name (CreateBucket can succeed for an owned bucket in us-east-1).
owned_buckets=$(aws s3api list-buckets --query 'Buckets[].Name' --output json) || exit 1
jq -e --arg name "$DEMO_BUCKET" 'index($name) == null' <<< "$owned_buckets" || exit 1
# us-east-1 only. Stop if create-bucket fails; do not run subsequent commands.
aws s3api create-bucket --bucket "$DEMO_BUCKET" --region us-east-1 || exit 1
aws s3api put-public-access-block --bucket "$DEMO_BUCKET" \
  --expected-bucket-owner "$DEMO_ACCOUNT_ID" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true || exit 1
aws s3api put-bucket-tagging --bucket "$DEMO_BUCKET" \
  --expected-bucket-owner "$DEMO_ACCOUNT_ID" \
  --tagging "TagSet=[{Key=Demo,Value=infrastructure-adoption},{Key=DemoId,Value=${DEMO_ID}},{Key=ManagedBy,Value=manual}]" || exit 1
```

This intentionally omits only ownership/environment tags. Do not upload objects or weaken S3 security for the failure demonstration. S3's default encryption remains in effect. The bucket resource in the adoption root manages tags; separate public-access and encryption configurations are not claimed as Terraform-managed resources in this narrow demo.

If setup partially fails, retain the exact name/account and inspect what succeeded. Fix only that bucket after approval or delete it using the empty-bucket cleanup below. Never retry tagging an arbitrary existing name.

## 3. Discover and inspect (read-only AWS calls)

This section uses ordinary local Terraform Search. For the separately public-preview **Enhanced Search with Terraform Policy** remote workflow, use the [live implementation plan](live-implementation-plan.md). Query policy findings are informational; plan/apply policy enforcement is the gate.

```bash
terraform -chdir=terraform/infrastructure-adoption/discovery init -backend=false
terraform -chdir=terraform/infrastructure-adoption/discovery query \
  -var="aws_account_id=$DEMO_ACCOUNT_ID" -var="aws_region=$AWS_REGION"
```

Discovery uses a separate root with no state ownership. The provider list schema supports only region, not name/tag filters. Results are limited to 20 and may include other buckets; do not assume the result is a complete inventory. If the target is absent or output is truncated, use the exact-ID path below instead of widening scope during a presentation.

To show configuration generation, after reviewing discovery scope:

```bash
terraform -chdir=terraform/infrastructure-adoption/discovery query \
  -var="aws_account_id=$DEMO_ACCOUNT_ID" -var="aws_region=$AWS_REGION" \
  -generate-config-out=generated.tf
```

`generated.tf` is ignored and may contain other candidate buckets and imports. **Never plan/apply it.** Inspect the selected bucket's generated resource/import only, then compare it with the curated `main.tf` and `imports.tf` one directory above. Generation is not approval to adopt every result. Do not copy generated configuration into the adoption root; it would duplicate addresses or expand scope. Keep generated artifacts private.

Exact-ID fallback and pre-import checks:

```bash
aws s3api head-bucket --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
aws s3api get-bucket-tagging --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
aws s3api get-bucket-location --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
aws s3api get-public-access-block --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
aws s3api list-objects-v2 --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID" --max-keys 1
```

Require matching `Demo` and `DemoId` tags, no objects, and the expected region (S3 returns null location for us-east-1). Confirm no other Terraform state owns this bucket. The declarative import uses the exact bucket name even when Search is unavailable.

## 4. Review noncompliance, then remediate

Copy `demo.tfvars.example` to ignored `demo.tfvars`; fill the exact account, region, name, demo ID, and owner. Leave `import_existing=true`. Set `compliant_tags=false` for the first plan.

CE path (no `cloud.tf`):

```bash
terraform -chdir=terraform/infrastructure-adoption init
terraform -chdir=terraform/infrastructure-adoption plan -var-file=demo.tfvars
```

Expected baseline: one import to `aws_s3_bucket.adopted`, no bucket create/replacement/delete, and the baseline tags. Stop on any unexplained changes. The CE plan does not enforce tfpolicy. Show the failing synthetic fixtures separately with `tfpolicy test`; an expected failure reported as a passing test means the policy correctly rejected its fixture.

HCP path: follow [HCP setup](hcp-setup.md) first. The same plan command starts a **remote run** and requires explicit approval. Inspect mandatory policy evaluation of the noncompliant bucket, including no-op/import-only evaluation. This behavior must be confirmed in a live rehearsal; local fixtures are not evidence of remote enforcement. Do not apply the failing run.

Change `compliant_tags=true`, then request approval for the next remote run if using HCP. Review the plan: exactly one import and an in-place tag update, no resource creation, deletion, or replacement. `prevent_destroy=true` guards the bucket and `force_destroy=false` prevents automatic emptying.

Only after explicit approval, use `terraform apply -var-file=demo.tfvars` and review/confirm its final plan, or confirm the approved HCP run. If the plan differs from what was approved, stop. HCP policies must pass before apply.

## 5. Verify results

```bash
terraform -chdir=terraform/infrastructure-adoption state list
aws s3api get-bucket-tagging --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
terraform -chdir=terraform/infrastructure-adoption plan -var-file=demo.tfvars
```

The final plan is another remote run in HCP and needs authorization. Expect only `aws_s3_bucket.adopted` in state, unchanged bucket identity, the required tags, and a no-change plan. Record actual run IDs/status privately. Do not export state or raw plan JSON into the public repository.

## 6. Reset and cleanup (separate approval required)

The repeatable reset destroys the empty disposable bucket, then recreates a new baseline. Do not use `terraform state rm` to manufacture an unmanaged resource or delete a workspace while it still owns the bucket.

**Before import was applied:** there is no Terraform ownership. Verify the account again, `Demo`/`DemoId`, public-access block, and no objects, versions, delete markers, or object lock. Then delete only the exact empty bucket:

```bash
aws s3api get-bucket-versioning --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
aws s3api list-object-versions --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID" --max-keys 1
aws s3api delete-bucket --bucket "$DEMO_BUCKET" --expected-bucket-owner "$DEMO_ACCOUNT_ID"
```

Do not run deletion until inspection confirms the disposable scope. Deletion fails if anything is in the bucket. Never add `--force` or remove objects automatically. If setup never reached tagging, use the original successful create evidence to establish ownership before cleanup approval.

**After successful import:** use the owning Terraform root/workspace. Make a reviewed temporary local change to `main.tf`, setting `prevent_destroy=false`. Set `import_existing=false` in the approved variable source for teardown. Then:

```bash
terraform -chdir=terraform/infrastructure-adoption plan -destroy -var-file=demo.tfvars
# After approval of exactly one bucket deletion:
terraform -chdir=terraform/infrastructure-adoption destroy -var-file=demo.tfvars
terraform -chdir=terraform/infrastructure-adoption state list
```

For HCP, both commands create remote runs and require authorization; supply the temporary teardown configuration through the chosen CLI workflow. No objects are purged automatically. Verify state is empty and AWS confirms the bucket is absent under valid credentials (a 403 is not proof of deletion).

Restore `prevent_destroy=true` and `import_existing=true` by editing only those values; do not use a whole-repository reset. Choose a fresh demo ID and repeat steps 1–4 after new setup approval. Remove/archive generated discovery files outside the repository before generating again. Retain private run evidence according to your normal policy.

If retiring the HCP environment, verify every owning state is empty before separately approving policy detachment and workspace/project deletion. Remove any demo-only IAM roles/trust relationships after confirming no other consumer uses them. Check HCP billing/credit status; deleting a workspace is not cancellation of an organization plan.
