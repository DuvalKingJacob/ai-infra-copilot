# Infrastructure adoption demo

Adopt one empty disposable S3 bucket into an independent Terraform root, demonstrate a tag-policy failure, and review a compliant plan. This root has no relationship to `app-platform` state or resources. Use the same files and commands with Codex, IBM Bob, or a terminal; no AI client is required.

## Start here

- [Demo and capability boundaries](../../docs/infrastructure-adoption/README.md)
- [Setup, rehearsal, reset, and cleanup](../../docs/infrastructure-adoption/runbook.md)
- [HCP setup and trial eligibility](../../docs/infrastructure-adoption/hcp-setup.md)
- [Local validation evidence](../../docs/infrastructure-adoption/validation.md)
- [Policy and fixture tests](../../policies/infrastructure-adoption/README.md)

## Local validation

Use Terraform 1.17.3, AWS provider 6.75.0 (locked), and tfpolicy 0.5.0 for the complete validated baseline. The CE configuration permits Terraform >=1.14; the HCP policy path uses >=1.17. Provider and policy-schema downloads require internet access. Bash is required for the validation wrapper.

From the repository root:

```sh
terraform/infrastructure-adoption/validate.sh
```

If the binaries are outside PATH:

```sh
TERRAFORM_BIN=/path/to/terraform TFPOLICY_BIN=/path/to/tfpolicy \
  terraform/infrastructure-adoption/validate.sh
```

The wrapper copies only the configuration, lock file, and mocked tests into a temporary directory. It does not copy `cloud.tf`, variables, state, or credentials. It initializes providers, validates syntax, executes mocked plan tests, then validates/tests the policies. It never runs discovery, live plans, imports, applies, or destroys. `tfpolicy` may cache provider schemas locally.

For the CE-only learning path, run `terraform init -backend=false`, `terraform validate`, and `terraform test` in a clean copy without `cloud.tf`. These tests simulate provider responses; they do not verify AWS authentication, imports, or HCP enforcement.

`demo.tfvars.example` contains synthetic values. Real variable files, generated discovery configuration, plan JSON, local state, and `cloud.tf` are ignored. Preserve the dependency lock files. Review `git status` and staged content before any future publication.
