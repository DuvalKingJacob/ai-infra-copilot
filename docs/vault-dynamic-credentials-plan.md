# HCP Vault Dedicated + HCP Terraform: Vault-backed AWS dynamic credentials

Status: **assessment only. Nothing in this document has been executed.**
No Vault, AWS IAM, workspace variable, workspace setting, or infrastructure change was made while preparing it.

Evidence labels used below:

- **[Documented]** stated in HashiCorp documentation retrieved on 2026-10-20.
- **[Observed]** read directly from HCP Terraform, GitHub, or the repo.
- **[Inference]** my reasoning from the above. Confirm before relying on it.
- **[Unverified]** could not be confirmed from available sources.

Sources: the HashiCorp pages for Vault-backed dynamic credentials (index and AWS), dynamic credentials with the Vault
provider, workload identity tokens, IP ranges, Terraform Actions in HCP Terraform, and the HCP Vault Dedicated pages
for public access, namespaces, constraints and limitations, and AWS PrivateLink. HashiCorp's example Terraform for this
pattern lives at `hashicorp/terraform-dynamic-credentials-setup-examples`, directory `vault-backed/aws`.

Do not confuse this with **HCP Vault Secrets** (`hcp-vault-secrets-backed` in the docs tree). That is a different,
deprecated product and its configuration does not apply to a Vault Dedicated cluster.

---

## 1. PR #1 speculative plan at `d33a7f3`

**A fresh speculative plan exists and it is clean.** No apply was triggered.

| Item | Value |
| --- | --- |
| Run | `run-wR2JouLhWCsnwZyo` [Observed] |
| Plan | `plan-MB9TR5cegAsZHtyw` [Observed] |
| Type and status | plan-only, `planned_and_finished`, not errored, `applyable: true` [Observed] |
| Created | 2026-10-20 21:37:48Z, finished 21:38:51Z [Observed] |
| Terraform version | 1.17.0-beta2 [Observed] |
| Commit status on `d33a7f3` | HCP Terraform status `pending` at 21:38:00Z, `success` at 21:39:03Z [Observed] |
| Run to commit link | Inferred from the status timestamps and the run message. I did not read the run's VCS SHA directly. [Inference] |

Plan content [Observed in the plan JSON]:

- **4 to add, 0 to change, 0 to destroy.**
  - `aws_cloudwatch_log_group.verify_ecs_health`
  - `aws_iam_role.verify_ecs_health`
  - `aws_iam_role_policy.verify_ecs_health`
  - `aws_lambda_function.verify_ecs_health`
- Every existing resource is `no-op`: ECS cluster, service, task definition, task execution role and its attachment,
  security group, CPU alarm, `/ecs/payments-api` log group, and the S3 bucket.
- ECS `desired_count` stays **6**, task definition revision 2, no load balancer.
- `verify_expected_task_count` is null, so the Action falls back to `desired_count` (6). `verify_fail_on_fail` is true.
- `action.aws_lambda_invoke.verify_ecs_health` is declared in the configuration with **no planned invocation** and no
  trigger.
- Provider constraints in the plan: `aws ~> 6.67.0`, `archive ~> 2.7`, matching the committed lock file.

Two earlier speculative runs exist for the earlier commits: `run-X5xeDzHuvn2bDNGx` (`af5f1b6`) and
`run-f3BoxMzoBfG5v6D5` (`a364990`). Both finished with `success` statuses.

Caveats:

- The run object's `policy-checks` relationship is empty. The tfpolicy set `ai-infra-capacity-policy` reports through
  policy evaluations, which I did not query. The `success` commit status means nothing blocked the plan.
- A plan cannot prove the run role can create the new resources. Per the earlier read-only IAM assessment, the role
  currently lacks the Lambda and IAM write actions. **Merging PR #1 before the IAM change is applied would start an
  auto-apply run that fails with `AccessDenied` partway through.** Treat the IAM approval as a hard gate before merge.

---

## 2. Current state

| Item | Value |
| --- | --- |
| HCP Terraform org / workspace | `Vearadyn` / `ai-infra-copilot` (`ws-CEELez65xPTRDHfH`) [Observed] |
| Workspace project name | `ai-infra-copilot` (from the existing AWS trust subject) [Observed earlier] |
| AWS auth today | HCP Terraform native OIDC to IAM role `hcp-terraform-ai-infra-copilot` [Observed] |
| Auth variables present | `TFC_AWS_PROVIDER_AUTH=true`, `TFC_AWS_WORKLOAD_IDENTITY_AUDIENCE=aws.workload.identity`, `TFC_AWS_RUN_ROLE_ARN=arn:aws:iam::009365819213:role/hcp-terraform-ai-infra-copilot` [Observed] |
| Vault variables present | **None.** No `TFC_VAULT_*` variable exists in the workspace today. [Observed] |
| Auto-apply | On (reported on the run object) [Observed] |
| Execution mode | Remote (HCP Terraform managed runners) [Observed earlier] |
| `provider "aws"` block | Region only, no credentials [Observed earlier] |

The historical ECS remediation runs are **not** assumed to have used Vault. The workspace variables above show
native OIDC only, and no Vault configuration is known to have existed.

---

## 3. How the integration works

The documented flow has two independent trust links, which is why the two-organization setup is not a problem.

```mermaid
sequenceDiagram
    participant R as HCP Terraform run (org Vearadyn)
    participant V as HCP Vault Dedicated (admin namespace)
    participant A as AWS STS (account 009365819213)
    R->>V: 1. JWT login (workload identity token, aud = vault.workload.identity)
    V->>R: verify signature via https://app.terraform.io/.well-known/jwks
    V-->>R: 2. short-lived Vault token (policy limited to one aws/sts path)
    R->>V: 3. read aws/sts/<vault-role>
    V->>A: 4. sts:AssumeRole using the engine's IAM user
    A-->>V: temporary credentials
    V-->>R: 5. credentials written to a shared credentials file for the AWS provider
```

1. **HCP Terraform to Vault** uses the JWT auth method. HCP Terraform signs a workload identity token per run phase,
   and Vault validates it against HCP Terraform's public keys. [Documented]
2. **Vault to AWS** uses the AWS secrets engine. In `assumed_role` mode Vault calls `sts:AssumeRole` on a role you
   name and hands the temporary credentials back. [Documented]
3. HCP Terraform writes those credentials into the run environment for the AWS provider. They are valid only for that
   plan or apply phase. [Documented]

No Vault provider block is needed in the Terraform code. HCP Terraform performs the login itself. The AWS provider
block stays region-only, which matches your constraint. [Documented]

---

## 4. Two HCP organizations: what changes and what does not

The Vault cluster lives in one HCP organization (the HashiCorp Cloud Platform side). The workspace lives in HCP
Terraform organization `Vearadyn`. These are separate identity domains.

**Nothing in the documented flow links the two organizations.** Trust is established only through the OIDC token:

- Vault trusts `https://app.terraform.io` as an issuer and fetches its public keys over the network. [Documented]
- Vault authorizes by **claims inside the token**, not by any HCP organization membership. [Documented]
- The workspace never authenticates to the HCP platform that hosts Vault. It authenticates to the cluster's Vault API
  endpoint only. [Documented]

Consequences:

1. **The role must bind the Terraform organization name.** The documentation warns to check at minimum the audience and
   the organization, "to prevent unauthorized access from other HCP Terraform organizations". Because Vault does not
   know which HCP Terraform org is yours, a role bound only on `aud` would accept any HCP Terraform org's tokens.
   [Documented]
2. **No HCP service principal is required for the run path.** A service principal is only needed for HCP platform
   automation such as the PrivateLink API. It is not part of the run credential flow. [Inference]
3. **Whoever administers the Vault cluster's HCP organization must make the Vault changes.** You cannot do this from
   `Vearadyn`. The cluster is created and managed in its own HCP organization, so you need an admin on that side.
   **Requires your confirmation** that you have that access, or who does. [Unverified]
4. **Billing, audit, and ownership differ per organization.** Vault audit logs show the JWT entity alias, which is the
   `terraform_full_workspace` value. That is the cross-organization traceability link. [Documented]

---

## 5. Exact configuration required

Values in `<angle brackets>` are unknown to me and need your input. Everything else is derived from the
environment above.

### 5.1 Vault: namespace

HCP Vault Dedicated reserves the root namespace for HashiCorp. All customer configuration lives under `admin` or a
child namespace. [Documented]

- Recommended: create a child namespace for this integration, for example `admin/tfc-demo`. This keeps the JWT
  method, AWS engine, and policy out of the broad `admin` namespace. [Inference]
- Every Vault CLI command below needs `VAULT_NAMESPACE=admin/tfc-demo` or `-namespace=admin/tfc-demo`.
- The workspace variable `TFC_VAULT_NAMESPACE` must carry the **full path**, `admin/tfc-demo`. [Documented]

### 5.2 Vault: JWT auth method

```shell
vault auth enable -path=jwt jwt

vault write auth/jwt/config \
    oidc_discovery_url="https://app.terraform.io" \
    bound_issuer="https://app.terraform.io"
```

Both values are the HCP Terraform root address, with scheme and no trailing slash. [Documented]

### 5.3 Vault: JWT role

One role covering both phases, bound to this workspace only. Use the **exact** workspace subject, not a wildcard
workspace, so another workspace in `Vearadyn` cannot use it.

```json
{
  "role_type": "jwt",
  "policies": ["tfc-aws-payments"],
  "bound_audiences": ["vault.workload.identity"],
  "bound_claims_type": "glob",
  "bound_claims": {
    "sub": "organization:Vearadyn:project:ai-infra-copilot:workspace:ai-infra-copilot:run_phase:*"
  },
  "user_claim": "terraform_full_workspace",
  "token_ttl": "20m"
}
```

Notes:

- The subject format is `organization:<org>:project:<project>:workspace:<workspace>:run_phase:<phase>`. [Documented]
- The project segment `ai-infra-copilot` comes from the existing AWS trust policy, which uses the same subject
  prefix. Re-confirm it against the workspace's actual project before applying. [Observed earlier]
- `bound_audiences` must equal the workspace variable `TFC_VAULT_WORKLOAD_IDENTITY_AUDIENCE`. The default is
  `vault.workload.identity`. [Documented]
- Do not use a bare `organization:Vearadyn:*` pattern. It would let every workspace in the org obtain these AWS
  credentials. [Inference]
- Use a **renewable** token with a short TTL. The documentation recommends about 20 minutes. A non-renewable token is
  capped at 2 hours. [Documented]
- `user_claim = terraform_full_workspace` ties the Vault entity to the workspace name. Renaming the workspace later
  creates a new entity, so update the alias first if that ever happens. [Documented]

Split roles per phase are possible and I recommend them for the final design (see the closing note in section 6), but
they are not required for the first test.

### 5.4 Vault: AWS secrets engine

```shell
vault secrets enable -path=aws aws
```

Root credentials for the engine are an **IAM user's access key** that Vault holds. This is the one long-lived secret in
the design, and it is the main security trade-off against native OIDC (see section 9). [Documented]

Engine role, using `assumed_role` so Vault returns STS credentials with an AWS-side expiry:

```shell
vault write aws/roles/tfc-ai-infra-copilot \
    credential_type=assumed_role \
    role_arns=arn:aws:iam::009365819213:role/<new-vault-run-role>
```

`credential_type` here must match `TFC_VAULT_BACKED_AWS_AUTH_TYPE`. The other documented types, `iam_user` and
`federation_token`, have different limits. `iam_user` can hit AWS eventual-consistency delays, which
`TFC_VAULT_BACKED_AWS_SLEEP_SECONDS` mitigates. `assumed_role` avoids that. [Documented]

Rotating the engine's root key is available through Vault's rotate-root operation. If you use it, any Terraform that
manages the IAM user will show drift. [Documented]

### 5.5 Vault: policy

Least privilege, with exactly one credential path. The three `auth/token/*` paths are required because HCP Terraform
renews and revokes its own token. [Documented]

```hcl
path "auth/token/lookup-self" { capabilities = ["read"] }
path "auth/token/renew-self"  { capabilities = ["update"] }
path "auth/token/revoke-self" { capabilities = ["update"] }

path "aws/sts/tfc-ai-infra-copilot" { capabilities = ["read"] }
```

Do not use the HashiCorp documentation's `secret/*` read example. That path is unnecessary here and would widen
access. [Inference]

Write this as Vault policy `tfc-aws-payments` (the name the JWT role in 5.3 references). HashiCorp's own example
grants `read` on `aws/sts/<role>` for an `assumed_role` engine role. I did not verify which path HCP Terraform reads
for `iam_user` or `federation_token`, so if you change `credential_type`, re-check the path. [Documented for
`assumed_role`, Unverified otherwise]

### 5.6 AWS: IAM trust relationships (not applied; approval needed)

Two new objects, both created by you or with your explicit approval. The existing role stays untouched.

1. **IAM user for the Vault engine**, for example `vault-aws-engine-ai-infra-copilot`.
   - Inline policy allows only `sts:AssumeRole` on the new role below.
   - Optional: `iam:GetUser`, `iam:CreateAccessKey`, `iam:DeleteAccessKey`, `iam:ListAccessKeys` on itself, only if you
     want Vault to rotate its own key (HashiCorp's example grants these). [Documented]
   - Its access key is the one static secret in the design. It must be entered into Vault by the person who creates it,
     not pasted into chat, the repo, or a workspace variable.
2. **New run role**, for example `hcp-vault-ai-infra-copilot`.
   - Trust policy: principal is the IAM user above, action `sts:AssumeRole`. Consider an `sts:ExternalId` condition and
     a matching `external_id` on the Vault engine role. I have not verified that parameter name. [Unverified]
   - Permissions: initially an exact copy of today's run role (`ReadOnlyAccess`, `AmazonECS_FullAccess`,
     `CloudWatchFullAccess`, inline `app-platform-demo-permissions`) **plus** the draft statements in
     [`hcp-run-role-verify-ecs-health.draft.json`](iam/hcp-run-role-verify-ecs-health.draft.json).
   - Do not add the Vault user to the existing `hcp-terraform-ai-infra-copilot` trust policy. A separate role keeps the
     native OIDC path fully intact, so rollback is only a variable change. [Inference]

Why a new role matters for sequencing: the draft Lambda/IAM statements must end up on whichever role the workspace
actually uses. If you apply them to the old role now and cut over later, you must apply them again to the new role.
**Decision for you** (section 10, D3).

For the test workspace use a third role with minimal permissions (even none: `sts:GetCallerIdentity` needs no
permission), so the proof of the credential flow does not touch the production permission set.

### 5.7 HCP Terraform workspace variables

All are **environment variables**. Nothing here has been created. [Documented unless noted]

| Variable | Value | Notes |
| --- | --- | --- |
| `TFC_VAULT_PROVIDER_AUTH` | `true` | Required. No default-variable form. |
| `TFC_VAULT_ADDR` | `<cluster URL, with https://>` | Required. Mark sensitive if you prefer. |
| `TFC_VAULT_RUN_ROLE` | `tfc-role` | The Vault **JWT** role from 5.3. |
| `TFC_VAULT_NAMESPACE` | `admin/tfc-demo` | Full namespace path. |
| `TFC_VAULT_AUTH_PATH` | `jwt` | Only needed if mounted elsewhere. |
| `TFC_VAULT_WORKLOAD_IDENTITY_AUDIENCE` | `vault.workload.identity` | Default. Must equal `bound_audiences`. |
| `TFC_VAULT_BACKED_AWS_AUTH` | `true` | Required. No default-variable form. |
| `TFC_VAULT_BACKED_AWS_AUTH_TYPE` | `assumed_role` | Must match the engine role's `credential_type`. |
| `TFC_VAULT_BACKED_AWS_RUN_VAULT_ROLE` | `tfc-ai-infra-copilot` | The **engine** role from 5.4. |
| `TFC_VAULT_BACKED_AWS_RUN_ROLE_ARN` | `arn:aws:iam::009365819213:role/hcp-vault-ai-infra-copilot` | Required for `assumed_role`. |
| `TFC_VAULT_BACKED_AWS_MOUNT_PATH` | `aws` | Default, can be omitted. |
| `TFC_VAULT_CLIENT_TIMEOUT` | `60` | Default. Raise only if Vault is slow to respond. |

Optional split roles: `TFC_VAULT_PLAN_ROLE`, `TFC_VAULT_APPLY_ROLE`, `TFC_VAULT_BACKED_AWS_PLAN_VAULT_ROLE`,
`TFC_VAULT_BACKED_AWS_APPLY_VAULT_ROLE`, `TFC_VAULT_BACKED_AWS_PLAN_ROLE_ARN`, `TFC_VAULT_BACKED_AWS_APPLY_ROLE_ARN`.
Each falls back to the corresponding `RUN` variable.

Variables that exist today and are affected by cutover [Observed]:

| Variable | Current value |
| --- | --- |
| `TFC_AWS_PROVIDER_AUTH` | `true` |
| `TFC_AWS_WORKLOAD_IDENTITY_AUDIENCE` | `aws.workload.identity` |
| `TFC_AWS_RUN_ROLE_ARN` | `arn:aws:iam::009365819213:role/hcp-terraform-ai-infra-copilot` |

Record these exact values. They are your rollback.

Provider configuration: the AWS block stays region-only, and no Vault provider block is added. The
`tfc_vault_backed_aws_dynamic_credentials` Terraform variable and `shared_credentials_files` argument are needed only
for multiple provider configurations, which this workspace does not use. [Documented]

Whether `TFC_AWS_PROVIDER_AUTH` and `TFC_VAULT_BACKED_AWS_AUTH` can both be `true` at once is **not documented**, so
I would not run them together in the production workspace. [Unverified]

---

## 6. How the credentials serve ECS and the Lambda Action

**One credential set per run phase, shared by everything in that phase.** Nothing is specific to ECS or to the Action.

| Work | Which credentials | Needs from the run role |
| --- | --- | --- |
| Plan and refresh of existing ECS, IAM, S3, CloudWatch resources | Plan-phase Vault credentials | Read access (already in `ReadOnlyAccess`) |
| Apply of ECS changes, for example a `desired_count` remediation | Apply-phase Vault credentials | `AmazonECS_FullAccess` (already present) |
| Creating the Lambda, its role, role policy, log group | Apply-phase Vault credentials | The draft statements (not present today) |
| **Invoking** the Lambda through the Action | The credentials of the run that invokes it | `lambda:InvokeFunction` on the one function (in the draft) |
| What the Lambda does when it runs (`ecs:DescribeServices`) | **Not Vault.** The Lambda's own execution role | Defined in `verify-ecs-health.tf`, unchanged |

Points that follow:

1. **The Lambda never sees Vault credentials.** Its execution role is an AWS service role created by Terraform. Vault
   only affects who is allowed to create and invoke it. [Observed in the plan: execution role has
   `ecs:DescribeServices` on the one service ARN plus its own log writes]
2. **The Action invocation is an ordinary run.** Invoking from the Actions page starts a new run, so it will perform a
   Vault JWT login like any other run, then call `lambda:InvokeFunction` with the resulting credentials. [Documented
   for the Actions page; the credentials step is Inference]
3. **Query runs use the plan-phase configuration.** The repo contains `main.tfquery.hcl`, so any query run will also
   authenticate through Vault once cutover happens. [Documented]
4. **The ECS check scope is unchanged.** Moving credentials does not alter what the Lambda verifies: service
   stability, not application health.
5. **Same permissions at cutover.** The new role mirrors the old one, so the existing ECS runs should behave
   identically. A plan showing any change to ECS after cutover would indicate a mistake, not an expected effect.

Optional improvement, not required for the demo: use separate plan and apply roles so a plan-only run (including every
PR speculative plan) cannot hold write permissions. This matches the documented `PLAN`/`APPLY` variables and is the
strongest argument for the Vault pattern, but it changes behavior and should be a deliberate later step.

---

## 7. Network connectivity and secure validation

### 7.1 What must be reachable

Three paths, all over HTTPS. The Vault API port is 8200, as stated on the PrivateLink page. [Documented]

| Path | Needed for | Direction |
| --- | --- | --- |
| HCP Terraform run to the Vault cluster API | JWT login and reading `aws/sts/...` | Outbound from HCP Terraform runners |
| Vault cluster to `https://app.terraform.io/.well-known/openid-configuration` and `/.well-known/jwks` | Verifying token signatures | Outbound from Vault |
| Vault cluster to AWS STS | `sts:AssumeRole` | Outbound from Vault |

The second path is satisfied automatically for HCP Vault Dedicated because both HCP Terraform's metadata endpoints and
STS are public internet services. [Inference]

### 7.2 The hard constraint: public versus private cluster

- Development-tier clusters default to **public** access. All other tiers default to **private**. [Documented]
- A public cluster can use an **IP allow list** of public CIDRs. The allow list is off by default. [Documented]
- A private cluster is reachable only through a peering, transit gateway, or PrivateLink connection from a network you
  control. [Documented]

**HCP Terraform remote runners are not in your network and do not have published stable IPs.** The IP ranges API lists
ranges for `api`, `notifications`, `sentinel`, and `vcs` only. HashiCorp states that it does **not** publish the ranges
used by workspaces doing Terraform operations in remote execution mode. [Documented] I confirmed the live API returns
exactly those four keys, and `notifications`, `sentinel`, and `vcs` share the same 14 addresses. [Observed]

Therefore, for this workspace (remote execution):

| Cluster access mode | Works with remote execution? | Detail |
| --- | --- | --- |
| Public, no allow list | **Yes** | Reachable. Weakest network posture. Protection is JWT claim binding and TLS only. |
| Public with allow list | **No, not reliably** | Remote run egress IPs are unpublished. Allow-listing the published `api`/`vcs` ranges would not cover runs. [Inference] |
| Private only (peering, TGW, PrivateLink) | **No** | Remote runners cannot reach a private address. |

To use a private or allow-listed cluster, the workspace must switch to **Agent execution mode** with an HCP Terraform
agent running inside your network, and HashiCorp states agents are how you limit to specific CIDRs. [Documented] That
is a workspace setting change, a significant change to the demo path, and it needs your approval.

Check which mode the cluster is in before anything else. **This is the first unknown** and drives the whole plan.
Possible findings and consequences:

| Finding | Consequence |
| --- | --- |
| Public, allow list off | Remote execution works. Recommend adding strong claim binding and accept the exposure for a demo. |
| Public, allow list on | Add a decision: widen the list, or move to agents. |
| Private only | Remote execution cannot work. Agents (or temporary public access) required. |

Also a Dedicated-specific limit to be aware of: the constraints page says **Workload Identity Federation (WIF) is not
supported in HCP Vault Dedicated**, including "all Vault WIF functionality, including auth methods, secrets engines,
and Secrets Sync". [Documented] The page does not define the term. This plan relies on the ordinary **JWT** auth
method validating HCP Terraform's tokens, plus the AWS secrets engine using an IAM user key. Neither is described as
WIF there, but I could not confirm that the JWT method is unaffected, and I could not tell whether HashiCorp's AWS
secrets-engine WIF feature (which this plan does not use) is the thing excluded. [Unverified] This is the single
biggest risk to the plan, and the test workspace in section 8 (phase 2) exists to settle it before anything else is
touched. If you can get a one-line answer from HashiCorp support, do.

Rate limits: the Small tier is capped at about 400 requests per second. Two runs' worth of logins is far below
that. [Documented]

### 7.3 Secure validation (no secrets exposed)

Do these in order. None needs any token pasted into chat.

1. **Name resolution and TLS only**, from your laptop, no auth:
   ```shell
   curl -sS -o /dev/null -w '%{http_code} %{ssl_verify_result}\n' "$VAULT_ADDR/v1/sys/seal-status"
   ```
   `sys/seal-status` is listed as one of the few `/sys` endpoints available on Dedicated. [Documented] That it needs
   no token is my understanding of Vault's behavior, not something the Dedicated page says. [Unverified] Expect `200`
   and `0` (verified TLS). A timeout means the network path is closed.
2. **From the same network position HCP Terraform will use**, which a laptop is not. The test workspace in section 8
   (phase 2) is the only honest check, because remote-runner egress cannot be reproduced locally.
3. **Confirm the issuer metadata Vault will fetch**, from anywhere:
   ```shell
   curl -sS https://app.terraform.io/.well-known/openid-configuration | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['issuer'], d['jwks_uri'])"
   ```
   Expect `https://app.terraform.io` and a `jwks` URL. This must equal `bound_issuer`.
4. **Confirm Vault's side has loaded the config**, with a short-lived admin session you create and discard:
   ```shell
   vault read auth/jwt/config
   ```
   Check `bound_issuer` and `oidc_discovery_url` only.
5. **Never** decode, print, or log the workload identity token, the Vault token, or STS credentials in a shared place.
   The identity token must be treated as a secret for its lifetime. In debugging, print claims you need, not the token.

Secure handling rules for whoever does the Vault work:

- The admin token for Dedicated is `hcp-root`, TTL 6 hours. It has full access to the `admin` namespace. Generate it
  only for the setup session, use it, then let it expire or revoke it. Do not edit the `hcp-root` policy. [Documented]
- Load the AWS engine's access key from a local file or prompt, never inline on the command line.
- If a command's output could contain a secret, redirect it, and do not paste it here.

---

## 8. Implementation plan

Order matters. The sequence below keeps the production workspace on native OIDC until Vault is proven elsewhere, and
it keeps PR #1 independent of the Vault work. Each phase lists its approval gate, tests, expected results, and rollback.

Safety rules for every phase:

- Never merge PR #1 or change the production workspace while a Vault change is half-finished. Auto-apply is on, so a
  merge starts a real apply immediately.
- Never assume a run used Vault. Confirm from the run itself (see "Evidence" in each phase).
- Record each phase's outcome before starting the next.

### Phase 0: Read-only discovery (no approval needed beyond what is already given)

| Step | Command or action | Expected result |
| --- | --- | --- |
| 0.1 | Get the Vault cluster URL, tier, and public/private setting from the HCP portal | Decides section 7.2 |
| 0.2 | `curl -sS https://app.terraform.io/.well-known/openid-configuration` | `issuer` is `https://app.terraform.io` |
| 0.3 | Confirm the workspace's project name in HCP Terraform | Matches the `project:` segment in 5.3 |
| 0.4 | Confirm who holds admin on the Vault cluster's HCP organization | A named person |
| 0.5 | Check AWS Organizations for SCPs that block `sts:AssumeRole` or IAM user creation | None blocking |
| 0.6 | Record the three current `TFC_AWS_*` values (section 5.7) | Saved outside the repo, for rollback |

Gate: none. **Stop if 0.1 shows a private-only cluster**, because remote execution cannot reach it (section 7.2).

### Phase 1: Build the Vault side in a test namespace (approval A1)

Performed by the Vault admin using a short-lived admin token. Nothing in AWS or HCP Terraform changes yet.

```shell
export VAULT_ADDR=<cluster URL>
export VAULT_NAMESPACE=admin
vault namespace create tfc-demo
export VAULT_NAMESPACE=admin/tfc-demo
vault auth enable -path=jwt jwt
vault write auth/jwt/config oidc_discovery_url="https://app.terraform.io" bound_issuer="https://app.terraform.io"
vault policy write tfc-aws-payments tfc-aws-payments.hcl          # contents from 5.5
vault write auth/jwt/role/tfc-role @vault-jwt-auth-role.json     # contents from 5.3
vault secrets enable -path=aws aws
```

The `aws/config/root` and `aws/roles/...` commands wait for the AWS side (Phase 2).

| Test | Command | Expected |
| --- | --- | --- |
| Config stored | `vault read auth/jwt/config` | `bound_issuer` and `oidc_discovery_url` equal `https://app.terraform.io` |
| Role stored | `vault read auth/jwt/role/tfc-role` | `bound_audiences` = `vault.workload.identity`; `bound_claims.sub` = the exact workspace subject; `policies` = `tfc-aws-payments` |
| Policy stored | `vault policy read tfc-aws-payments` | Exactly the four paths from 5.5 |

Rollback: `vault namespace delete tfc-demo` removes the method, role, policy, and engine together. Nothing else
depends on it yet.

### Phase 2: Prove the flow in a separate test workspace (approvals A2, A3, A4)

This is the decisive phase. It settles the WIF question (7.2) and the network question (7.2) without touching
`ai-infra-copilot`.

Needs:

- **A2.** A throwaway IAM user and a throwaway minimal role (5.6, test variant). AWS IAM creation: your approval.
- **A3.** A new HCP Terraform workspace, for example `vault-aws-test`, in a non-production project. Workspace creation:
  your approval. It must have its own exact `sub` for the JWT role (add a second bound claim value or a second role).
- **A4.** The workspace variables from 5.7, pointing at the test role and the test subject.

Test configuration (a few lines, no resources): the AWS provider with only `region`, a
`data "aws_caller_identity" "current" {}`, and an output of its `arn`. Nothing is created in AWS.

| Test | Action | Expected |
| --- | --- | --- |
| 2.1 | Queue a **plan-only** run in the test workspace | Plan succeeds. Output ARN is `arn:aws:sts::009365819213:assumed-role/<test-role>/...` |
| 2.2 | Confirm the ARN is **not** the native OIDC role | It names the Vault-assumed test role, not `hcp-terraform-ai-infra-copilot` |
| 2.3 | Negative: same config in a workspace whose `sub` is not bound | Run fails at Vault login with a permission error |
| 2.4 | Negative: change the workspace's audience to a wrong value | Run fails at Vault login |
| 2.5 | Negative: remove the `RUN_ROLE_ARN` | Run fails clearly, not silently falling back to a different identity |

Evidence: the run's plan log and the plan output, nothing else. Do not read the token.

Failure triage, in order: network (section 7.2), then WIF behavior on Dedicated (7.2), then claim mismatch (compare the
role's `bound_claims` to the documented subject format), then audience mismatch, then namespace path (full `admin/...`).

Rollback: delete the test workspace, delete the test IAM user's access key and role, and remove the test claim from
the Vault role. The production workspace is unaffected.

**Exit criteria:** 2.1 and 2.2 pass and 2.3 and 2.4 fail as expected. Without these, stop.

### Phase 3: Deploy the Lambda under the existing native OIDC (approvals A5, A6)

This is deliberately before any production Vault change, so each risk is isolated. It matches your planned sequence.

1. **A5.** Apply the draft IAM statements to `hcp-terraform-ai-infra-copilot` (or decide D3 to apply to the new role
   only; see 10).
2. Re-run the IAM policy simulator for the exact actions. All should be `allowed`.
3. **A6.** Merge PR #1. Auto-apply runs and creates 4 resources (section 1). Confirm the run's resource summary is
   `4 added, 0 changed, 0 destroyed` and ECS stays at 6.
4. Verify standalone Action invocation from the **Actions** page (needs the Standard plan or higher, which the
   workspace has). Invoke only after confirming the run succeeded. Expect `invoked successfully (status: 200 ...)`
   and no run error. A successful invocation alone is not proof of PASS. The Lambda raises on FAIL because
   `verify_fail_on_fail` is true. [Observed earlier]

Rollback: revert the merge (a revert run destroys the 4 new resources) and detach the added IAM statements.

### Phase 4: Production cutover to Vault-backed credentials (approvals A7, A8)

Preconditions: Phases 2 and 3 are complete and both pass.

1. **A7.** Create the new run role (5.6) with permissions mirroring the old role plus the draft statements.
2. **Lock the workspace** for the change window, so a VCS push cannot start an auto-applied run mid-change.
   Locking is a workspace setting. Include it in A8.
3. **A8.** Add the Vault variables (5.7), then set `TFC_AWS_PROVIDER_AUTH` to `false`. Do not delete the three
   `TFC_AWS_*` values yet.
4. Unlock, then run a **plan-only** run on the production workspace. Do not queue an applying run yet.

| Test | Expected |
| --- | --- |
| 4.1 Plan-only run completes | Succeeds, `0 to add, 0 to change, 0 to destroy`. ECS stays at 6. Any ECS change means stop and roll back. |
| 4.2 Credentials come from Vault | Plan succeeds with `TFC_AWS_PROVIDER_AUTH=false`. If it failed, you would see a credential error, not a plan. |
| 4.3 Re-invoke the Action from the Actions page | `invoked successfully (status: 200 ...)`, no run error |
| 4.4 Existing policy still evaluates | `ai-infra-capacity-policy` is still attached and evaluates |

Rollback (variables only, takes minutes, no AWS or Vault change needed):

1. Set `TFC_VAULT_BACKED_AWS_AUTH` to `false`, and `TFC_VAULT_PROVIDER_AUTH` to `false`.
2. Set `TFC_AWS_PROVIDER_AUTH` to `true`. The other two `TFC_AWS_*` values were never removed.
3. Queue a plan-only run. Expect `0 changes`.

### Phase 5: Cleanup (approval A9)

After a week of clean runs: delete the unused `TFC_AWS_*` variables, and either tighten or retire the old role's trust
policy. Do not remove the old role until the rollback window has passed. Also consider split plan/apply roles (section
6), a separate decision.

---

## 9. Security trade-offs to state honestly

| Property | Native OIDC (today) | Vault-backed |
| --- | --- | --- |
| Long-lived secret | None | **One** IAM user access key held by Vault |
| Credential lifetime | Short STS session | Short STS session (`assumed_role`) |
| Central credential management | AWS IAM per role | Vault policy, roles, and audit in one place |
| Exposure of HCP Terraform metadata endpoints | Public (AWS must fetch them) | Still public. HashiCorp's "keep OIDC metadata endpoints off the public internet" benefit is described for Terraform Enterprise [Documented]. For HCP Terraform, Vault must still reach `app.terraform.io` [Inference] |
| Extra network dependency | None | Run reaches Vault; Vault reaches HCP Terraform and STS |
| New failure points | None | Vault availability, Vault token, engine key rotation |
| Blast radius if Vault is misconfigured | n/a | A loose `bound_claims` lets other workspaces or orgs get AWS credentials |

The "Vault-backed" pattern is a **centralization and governance** story, not a "fewer secrets" story. The honest
framing for the audience is that it trades the AWS OIDC trust for a Vault trust plus one static key held in Vault.

---

## 10. Approval register

Nothing below has been done. Each item needs your explicit yes.

| ID | Approval | Why |
| --- | --- | --- |
| A1 | Vault changes: namespace, JWT method, role, policy, AWS engine | Vault admin access is needed in the other HCP organization |
| A2 | Create throwaway IAM user and minimal test role | AWS IAM change |
| A3 | Create the test workspace `vault-aws-test` | HCP Terraform workspace creation |
| A4 | Add Vault variables to the test workspace | Workspace variables |
| A5 | Apply the draft IAM statements to the chosen run role | AWS IAM change |
| A6 | Merge PR #1 | Starts an auto-applied run |
| A7 | Create the new Vault run role | AWS IAM change |
| A8 | Lock the production workspace, add Vault variables, set `TFC_AWS_PROVIDER_AUTH=false` | Workspace settings and variables |
| A9 | Delete old `TFC_AWS_*` variables and retire the old role | Irreversible cleanup |

Open decisions for you:

| ID | Decision | My recommendation |
| --- | --- | --- |
| D1 | Cluster network mode (public, allow-listed, or private) | Confirm first. Drives everything. A private cluster means agents or temporary public access. |
| D2 | Auto-apply during the cutover window | You said not to disable it. I propose to **lock** the workspace during Phase 4 instead, which blocks queued runs without changing auto-apply. Your call. |
| D3 | Apply the draft IAM statements to the old role, the new role, or both | Old role now (Phase 3), new role at cutover (Phase 4). Both end identical. |
| D4 | Who owns the Vault side | You need a named admin in the Vault cluster's HCP organization. |
| D5 | Single run role or split plan/apply roles | Single for the first pass; split afterward. |
| D6 | Whether to commit this document | It is an uncommitted file in the working tree. Committing it to PR #1 is a separate decision. |

### Things that would stop the plan

1. The Vault cluster is private-only and you do not want agents (7.2).
2. Test 2.1 fails because Dedicated does not support the JWT-to-AWS flow in practice (7.2, WIF).
3. An SCP blocks `sts:AssumeRole` from the Vault IAM user.
4. No admin is available on the Vault cluster's HCP organization.

---

## 11. Sources

HashiCorp documentation and examples retrieved 2026-10-20:

- Vault-backed dynamic credentials: index and AWS configuration
- Dynamic credentials with the Vault provider (JWT role, policy, variables)
- Workload identity tokens (claims, subject format)
- HCP Terraform IP ranges, and the live `app.terraform.io/api/meta/ip-ranges` response
- Manage Terraform actions (Actions page, invocation, plan requirement)
- HCP Vault Dedicated: manage public access, manage namespaces, constraints and limitations, AWS PrivateLink,
  configure private access
- `hashicorp/terraform-dynamic-credentials-setup-examples`, `vault-backed/aws`
