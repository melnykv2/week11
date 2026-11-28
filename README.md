# Terraform AWS Infrastructure with GitHub Actions CI/CD

![infra instance with multiple network](./img/03-multiple-network.png "infra instance with multiple network")

The Terraform code in [`infrastructure/`](./infrastructure) creates a VPC with an HTTP and a DB subnet, Apache instances (HTTP) and MariaDB instances (DB) in AWS (`eu-north-1`). The same code is deployed as separate **environments**: `test` and `production`.

> Previous tasks are preserved at the [`task-1`](https://github.com/melnykv2/week11/tree/task-1) and [`task-2`](https://github.com/melnykv2/week11/tree/task-2) tags.

## Environments

| | `test` | `production` |
|---|---|---|
| Settings | [`environments/test.tfvars`](./infrastructure/environments/test.tfvars) | [`environments/production.tfvars`](./infrastructure/environments/production.tfvars) |
| VPC | `10.10.0.0/16` | `192.168.0.0/16` |
| Instances | 1 HTTP + 1 DB | 2 HTTP + 3 DB |
| Terraform state | `env/test/terraform.tfstate` | `env/production/terraform.tfstate` |
| Approval before apply/destroy | no | yes (GitHub Environment `production`) |
| Automatic cleanup | every day at 22:00 UTC | never |

Every resource is tagged with `Environment = <name>`, and resource names include the environment (e.g. `vpc-test`, `week11-production-key`).

## Pipeline

[`.github/workflows/terraform.yml`](./.github/workflows/terraform.yml):

```
push / PR to main      ──► Lint and Security Check ──► Plan (test) + Plan (production)
Run workflow: apply    ──► Lint and Security Check ──► Plan (<env>) ──► [approval] ──► Apply and Terratest (<env>)
Run workflow: destroy  ──► [approval] ──► Destroy (<env>)
```

- **Checks:** `terraform fmt`, `validate`, TFLint and Trivy. If one fails, nothing after it runs.
- **Terratest** reads the expected values (CIDRs, instance counts) from the environment's `.tfvars` file. It checks the instances, the VPC and subnets, that the DB is not reachable from the internet, and the `Environment` tags.
- **Cleanup:** [`.github/workflows/cleanup-test.yml`](./.github/workflows/cleanup-test.yml) destroys `test` every night (and can be run manually).

## Setup

1. Create the S3 state bucket (with versioning).
2. In *Settings → Secrets and variables → Actions*, add the secrets `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, and the variable `TF_STATE_BUCKET`.
3. In *Settings → Environments*, add **Required reviewers** to `production`.

## How to create a new environment

Example: `staging`.

1. **Add a settings file** `infrastructure/environments/staging.tfvars`, with its own name, VPC/subnet CIDRs and instance lists:
   ```hcl
   environment         = "staging"
   vpc_cidr            = "10.20.0.0/16"
   network_http        = { subnet_name = "subnet_http", cidr = "10.20.1.0/24" }
   network_db          = { subnet_name = "subnet_db", cidr = "10.20.2.0/24" }
   http_instance_names = ["instance-http-1"]
   db_instance_names   = ["instance-db-1"]
   ```
2. **Add `staging`** to the `environment` options in `terraform.yml`. To also plan it on every push/PR, add it to the matrix list `["test", "production"]`.
3. **Optional:** create a GitHub Environment `staging` with protection rules. Without one, it is created automatically with no approval.
4. **Deploy:** *Actions → Terraform CI/CD → Run workflow* → action `apply`, environment `staging`.

The state key (`env/staging/terraform.tfstate`) and the Terratest expectations are derived from the environment name, so no other changes are needed. Delete the environment with action `destroy`.

## Challenges and solutions

| Challenge | Solution |
|---|---|
| One state file and fixed resource names (e.g. key pair `test-key`) made two environments overwrite or clash with each other | A state key per environment, and an `environment` variable used in names and tags |
| Terratest had the expected values hardcoded | It reads them from the environment's `.tfvars` file |
| The cleanup workflow could not be run or scheduled from a branch: GitHub only offers *Run workflow* and `schedule` for workflows on the default branch | Tested it after merging to `main` |
| GitHub shows names of skipped jobs unevaluated, e.g. `Destroy (${{ inputs.environment }})` | Known GitHub limitation, cosmetic only |

## Test results

| Run | Result |
|---|---|
| [PR: checks + plan for both environments](https://github.com/melnykv2/week11/actions/runs/46192260942) | ✅ Both plans ran in parallel |
| [Apply `test`](https://github.com/melnykv2/week11/actions/runs/46192566379) | ✅ No approval needed, Terratest passed |
| [Apply `production`](https://github.com/melnykv2/week11/actions/runs/46193189930) | ✅ Approved, Terratest passed. Both environments ran side by side |
| [Cleanup `test`](https://github.com/melnykv2/week11/actions/runs/46194571419) | ✅ Only `test` was destroyed, `production` untouched |
| [Destroy `production`](https://github.com/melnykv2/week11/actions/runs/46194908761) | ✅ Approved, nothing left in AWS |
