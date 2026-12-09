# Local validation evidence

Executed 2026-12-08 on macOS arm64. No cloud resource operations, HCP workspace provisioning, policy attachments, remote runs, commits, or pushes were executed.

## Results

| Check | Observed result |
| --- | --- |
| Provider init | AWS 6.75.0 downloaded and signature verified by Terraform; dependency lock retained |
| Terraform formatting | Passed for the new root, tests, and discovery configuration |
| Terraform validate | Passed |
| Terraform test | 6 passed, 0 failed; mock provider, plan-only, import disabled in tests |
| Discovery validate -query | Passed with installed provider schemas; query was not executed |
| tfpolicy validate | Passed with AWS 6.75.0 provider schema |
| tfpolicy test | 13 resource fixtures passed, including 10 expected rejections; no skipped fixtures |
| Validation wrapper | Complete clean-copy run exited 0 |
| Shell syntax | validate.sh passed bash -n |
| Existing work | SHA-256 comparison: all 122 pre-existing tracked/untracked files unchanged |

[Captured validation output](validation-output.txt) contains the local tool results. Reproduce with:

```sh
TERRAFORM_BIN=/path/to/terraform TFPOLICY_BIN=/path/to/tfpolicy \
  terraform/infrastructure-adoption/validate.sh
```

## Dependencies and limitations

The initially installed Terraform was 1.15.8; tfpolicy was absent from PATH. Downloaded Terraform 1.17.3 and tfpolicy 0.5.0 into `/tmp/adoption-tools`, verified archive SHA-256 values against published HashiCorp checksum files, and used those temporary binaries. Existing tool installations were not replaced. The archive checks were checksum comparisons, not an independent signing-key verification. The temporary tools are not repository dependencies and may be removed by normal OS cleanup; install the documented versions or set binary paths before repeating validation.

The sandbox blocked registry DNS and local provider plugin startup. Approved executions outside the sandbox enabled provider downloads/schema loading and mocked validation. These permissions did not authorize cloud actions. The wrapper requires network access on a fresh machine; tfpolicy maintains its own schema cache.

AWS provider 6.75.0 schema inspection confirmed `aws_s3_bucket` list support with only `region` configuration. Query syntax passed; result limits, AWS API permissions, generated configuration, and actual bucket discovery were not exercised.

Mocked Terraform tests cover declared tags, the deliberate noncompliant baseline, force-destroy protection, and invalid input rejection. They do not prove import success, real account-ID rejection, resource deletion protection in a live run, remote policy ordering, IAM coverage, or cleanup success. Policy fixtures prove local policy behavior, including no-op evaluation, not HCP policy-set integration. No live plan or state was read.

The optional cloud configuration remains a non-active `.example` file. HCP organization eligibility, remaining credits, policy entitlement, and runtime policy version must be checked before live setup. IBM Bob skill/MCP setup was not tested. All live runbook outcomes are expectations pending an approved rehearsal.
