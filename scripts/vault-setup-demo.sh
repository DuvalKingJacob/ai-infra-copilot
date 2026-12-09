#!/usr/bin/env bash
# TechXchange demo: configure HCP Vault Dedicated so HCP Terraform runs get
# short-lived AWS credentials from Vault. Run this yourself; it never prints secrets.
#
# Prereqs: vault CLI (brew install hashicorp/tap/vault), aws CLI (account 009365819213),
#          python3, and a fresh admin token generated in the HCP portal (6h TTL).
# Re-runnable: each step is idempotent except creating the IAM access key (see step 6).
set -euo pipefail

export VAULT_ADDR="https://techexchange-vault-public-vault-0dcefa0f.00a297cd.z1.hashicorp.cloud:8200"
export VAULT_NAMESPACE="admin"

ACCT="009365819213"
IAM_USER="vault-aws-engine-ai-infra-copilot"
RUN_ROLE="hcp-vault-ai-infra-copilot"
ORG="Vearadyn"
PROJECT="ai-infra-copilot"
# Subjects allowed to log in. Second entry is the throwaway proof workspace; remove it afterwards.
SUBS=("organization:${ORG}:project:${PROJECT}:workspace:ai-infra-copilot:run_phase:*"
      "organization:${ORG}:project:${PROJECT}:workspace:vault-aws-test:run_phase:*")

command -v vault >/dev/null || { echo "vault CLI not found: brew install hashicorp/tap/vault"; exit 1; }
[ "$(aws sts get-caller-identity --query Account --output text)" = "$ACCT" ] || { echo "wrong AWS account"; exit 1; }

read -r -s -p "Vault admin token (hidden): " VAULT_TOKEN; echo
export VAULT_TOKEN

echo "1/6 connectivity + auth"
vault token lookup -format=json | python3 -c "import json,sys; d=json.load(sys.stdin)['data']; print('  policies:', d['policies'], 'ttl:', d['ttl'])"

echo "2/6 JWT auth method (this is the 'is JWT supported on Dedicated' test)"
vault auth list -format=json | grep -q '"jwt/"' || vault auth enable jwt
vault write auth/jwt/config oidc_discovery_url="https://app.terraform.io" bound_issuer="https://app.terraform.io"

echo "3/6 policy (one AWS path only)"
vault policy write tfc-aws - <<'EOF'
path "auth/token/lookup-self" { capabilities = ["read"] }
path "auth/token/renew-self"  { capabilities = ["update"] }
path "auth/token/revoke-self" { capabilities = ["update"] }
path "aws/sts/tfc-run"        { capabilities = ["read"] }
EOF

echo "4/6 JWT role bound to exact workspace subjects"
SUBS_JSON=$(printf '%s\n' "${SUBS[@]}" | python3 -c "import json,sys; print(json.dumps([l.strip() for l in sys.stdin if l.strip()]))")
python3 - "$SUBS_JSON" > /tmp/tfc-role.json <<'PY'
import json, sys
print(json.dumps({
  "role_type": "jwt", "user_claim": "terraform_full_workspace", "token_ttl": "20m",
  "policies": ["tfc-aws"], "bound_audiences": ["vault.workload.identity"],
  "bound_claims_type": "glob", "bound_claims": {"sub": json.loads(sys.argv[1])},
}))
PY
vault write auth/jwt/role/tfc-role @/tmp/tfc-role.json
rm -f /tmp/tfc-role.json

echo "5/6 AWS secrets engine + engine role"
vault secrets list -format=json | grep -q '"aws/"' || vault secrets enable aws
vault write aws/roles/tfc-run credential_type=assumed_role \
  role_arns="arn:aws:iam::${ACCT}:role/${RUN_ROLE}" default_sts_ttl=15m max_sts_ttl=1h

echo "6/6 IAM access key -> Vault (never printed)"
if [ "$(aws iam list-access-keys --user-name "$IAM_USER" --query 'length(AccessKeyMetadata)' --output text)" != "0" ]; then
  echo "  user already has a key; skipping so we do not mint a second secret."
  echo "  If Vault root config is missing, delete the key and rerun."
else
  CREDS=$(aws iam create-access-key --user-name "$IAM_USER" --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)
  KEY_ID=${CREDS%%$'\t'*}; SECRET=${CREDS##*$'\t'}; unset CREDS
  KEY_ID="$KEY_ID" SECRET="$SECRET" python3 -c "import json,os; print(json.dumps({'access_key':os.environ['KEY_ID'],'secret_key':os.environ['SECRET'],'region':'us-east-1'}))" \
    | vault write aws/config/root -
  unset KEY_ID SECRET
  echo "  stored. Waiting 15s for IAM propagation..."; sleep 15
fi

echo "verify: Vault can mint creds that resolve to the new role (secrets not printed)"
vault read -format=json aws/sts/tfc-run | python3 -c "
import json,sys,subprocess,os
d=json.load(sys.stdin)['data']
env=dict(os.environ, AWS_ACCESS_KEY_ID=d['access_key'], AWS_SECRET_ACCESS_KEY=d['secret_key'], AWS_SESSION_TOKEN=d['security_token'])
print('  caller:', subprocess.run(['aws','sts','get-caller-identity','--query','Arn','--output','text'],env=env,capture_output=True,text=True).stdout.strip())"
echo "done. Expect caller to contain: assumed-role/${RUN_ROLE}/"
