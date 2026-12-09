# Adoption tagging policy

Independent policy directory for the dedicated adoption workspace. Do not attach it globally or to `app-platform`.

`required-tags.policy.hcl` requires nonblank `Environment` and `Owner` tags and `ManagedBy = Terraform` on `aws_s3_bucket`. It evaluates create, update, and no-op operations, so an import-only plan with unchanged tags remains in scope. Delete is excluded to permit approved cleanup. Explicit `tags` are used instead of computed `tags_all`; this demo does not rely on provider default tags.

The policy uses `mandatory` enforcement in tfpolicy 0.5.0. Missing, null, empty, and whitespace values fail closed. The test fixtures are synthetic; they do not represent live plan results. Tests include passing create/update/no-op and failing unchanged noncompliant buckets.

```sh
tfpolicy validate --policies=policies/infrastructure-adoption
tfpolicy test --policies=policies/infrastructure-adoption
```

Run those commands from the repository root. Required: tfpolicy 0.5.0 and access to provider schemas for AWS 6.75.0. Terraform Policy is **GA** in HCP Terraform; Enhanced Search with Policy remains a separately labeled preview capability. See the [release-status reconciliation](../../docs/infrastructure-adoption/release-status.md). Local tests do not install an apply gate in Terraform CE. HCP policy-set attachment is a separate, approval-required step; see [HCP setup](../../docs/infrastructure-adoption/hcp-setup.md).

The policy set uses this directory as its VCS policies path. No Sentinel manifest or TFE provider configuration is required here; workspace targeting is configured in HCP after approval.
