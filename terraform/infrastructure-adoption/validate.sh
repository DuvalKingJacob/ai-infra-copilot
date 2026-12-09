#!/usr/bin/env bash
# Local-only validation. No query, live plan, import, apply, or backend activation.
set -euo pipefail
cd "$(dirname "$0")"
TF="${TERRAFORM_BIN:-terraform}"
POLICY="${TFPOLICY_BIN:-tfpolicy}"
command -v "$TF" >/dev/null
command -v "$POLICY" >/dev/null || { echo "Missing tfpolicy; install 0.5.0 (see README)." >&2; exit 1; }
# A copied checkout prevents an optional local cloud.tf or tfvars from affecting tests.
validation_dir=$(mktemp -d "${TMPDIR:-/tmp}/adoption-validation.XXXXXX")
trap 'rm -rf "$validation_dir"' EXIT
mkdir -p "$validation_dir/provider-cache"
export TF_PLUGIN_CACHE_DIR="$validation_dir/provider-cache"
cp terraform.tf providers.tf variables.tf locals.tf main.tf imports.tf outputs.tf .terraform.lock.hcl "$validation_dir/"
cp -R tests "$validation_dir/tests"
"$TF" fmt -check -recursive .
"$TF" -chdir="$validation_dir" init -backend=false -input=false -lockfile=readonly
"$TF" -chdir="$validation_dir" validate
"$TF" -chdir="$validation_dir" test
mkdir "$validation_dir/query"
cp discovery/terraform.tf discovery/main.tfquery.hcl .terraform.lock.hcl "$validation_dir/query/"
"$TF" -chdir="$validation_dir/query" init -backend=false -input=false -lockfile=readonly
"$TF" -chdir="$validation_dir/query" validate -query
"$POLICY" validate --policies=../../policies/infrastructure-adoption
"$POLICY" test --policies=../../policies/infrastructure-adoption
