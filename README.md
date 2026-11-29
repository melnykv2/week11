# Terraform AWS Infrastructure with GitHub Actions CI/CD

![infra instance with multiple network](./img/03-multiple-network.png "infra instance with multiple network")

The Terraform code in [`infrastructure/`](./infrastructure) creates a VPC with an HTTP and a DB subnet, Apache instances (HTTP) and MariaDB instances (DB) in AWS (`eu-north-1`). The same code is deployed as separate **environments**: `test` and `production`.

> Previous tasks are preserved at the [`task-1`](https://github.com/melnykv2/week11/tree/task-1), [`task-2`](https://github.com/melnykv2/week11/tree/task-2) and [`task-3`](https://github.com/melnykv2/week11/tree/task-3) tags.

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
- **Runner:** all jobs run on the self-hosted runner (`runs-on: [self-hosted, week11]`), see [Self-hosted runner](#self-hosted-runner). The nightly cleanup stays on GitHub-hosted runners, so it keeps working when the runner is down.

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

## Self-hosted runner

The pipeline runs on a self-hosted GitHub Actions runner: an EC2 instance created with Terraform from [`runner/`](./runner).

- **Instance:** `c7i-flex.large` (2 vCPU, 4 GB RAM), Ubuntu 24.04, 20 GB encrypted disk, IMDSv2
- **Network:** default VPC, **no inbound ports**. The runner only connects out to GitHub over HTTPS
- **Labels:** `self-hosted`, `Linux`, `X64`, `week11`. Jobs select it with `runs-on: [self-hosted, week11]`
- **First boot** ([`user-data.sh`](./runner/user-data.sh)): installs the packages and the runner app, registers it with the repository and runs it as a system service

### Install a runner

Requirements: Terraform, AWS credentials, and the S3 state bucket.

1. In GitHub, go to *Settings → Actions → Runners → New self-hosted runner* and copy the token from the `./config.sh … --token XXXX` line. It is valid for 1 hour.
2. Create the runner:
   ```bash
   cd runner
   terraform init -backend-config="bucket=<bucket>"
   terraform apply -var="runner_token=<TOKEN>"
   ```
3. After about 3 minutes, the runner appears as **Idle** in *Settings → Actions → Runners*.

### Remove a runner

1. Make sure no job is running on it.
2. `terraform destroy -var="runner_token=unused"` (the token is not needed, but the variable is required).
3. In *Settings → Actions → Runners*, remove the offline runner (*Remove runner → Force remove*).

### Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Job stuck at *"Waiting for a runner to pick up this job"* | Runner offline or busy, or it does not have all requested labels | Check *Settings → Runners*. Reboot the instance if offline (the service starts at boot). Queued jobs are cancelled after 24 h |
| `/usr/bin/env: 'node': No such file or directory` | `setup-terraform`'s wrapper needs Node.js, which `ubuntu-latest` has but a plain runner does not | `terraform_wrapper: false` |
| `The operation was canceled`, `signal: killed` | Out of memory; check the kernel log for `Out of memory: Killed process` | Use an instance with at least 4 GB. For Go builds, set `GOFLAGS=-p=1`, `GOMAXPROCS=1`, `GOGC=50` |
| Runner offline after an out-of-memory error | The runner app lost its connection | Reboot the instance |
| `Error acquiring the state lock` after a crash or a stopped runner | The killed job never released the lock | Make sure no run is active, then `terraform force-unlock <LOCK_ID>`, then run the job again |
| AWS resources exist but are not in the state (apply killed before it saved state) | Terraform did not get to write the state | Find them by the `Environment` tag and delete them in dependency order, then remove the lock |
| `InvalidParameterCombination … not eligible for Free Tier` | The AWS account is on the Free Tier plan | Use an eligible type (`aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true`) |
| Runner registration fails | The token expired (valid for 1 hour) | Create a new token and run `terraform apply` again |

### Benefits and drawbacks

| Self-hosted runner | GitHub-hosted runner |
|---|---|
| ✅ Tools and caches persist between jobs (Go build cache: Terratest 189 s → 4 s) | ✅ Nothing to maintain: a fresh, patched VM for every job |
| ✅ No per-minute charges, you choose the hardware | ✅ Free for public repositories; $0.006/min for private ones |
| ✅ Can reach private networks and resources | ✅ Jobs run in parallel without extra cost |
| ❌ Costs money all the time and needs maintenance (updates, incidents) | ❌ Per-minute cost grows with usage |
| ❌ Only has what you install (e.g. no Node.js); one job at a time per runner | ❌ Every job starts cold (no cache unless you add one) |
| ❌ Security risk on public repositories: fork PRs could run code on your server | |

**Recommendation:** for a team of 5 with this pipeline, stay on GitHub-hosted runners. Consider self-hosted runners when usage grows past about 12,000 minutes per month, when jobs need private network access or special hardware, or when warm caches save a lot of time. Always use them on private repositories only.

### Performance and cost

Measured on this repository (apply `test` + Terratest, from the run timings):

| Runner | RAM | Result | Whole run |
|---|---|---|---|
| GitHub-hosted (`ubuntu-latest`, public repo: 4 vCPU) | 16 GB | ✅ | 330 s |
| `t3.micro` | 1 GB | ❌ out of memory during `terraform apply` | – |
| `t3.small` | 2 GB | ❌ out of memory compiling Terratest | – |
| `c7i-flex.large`, first run | 4 GB | ✅ | 386 s (compiling Terratest: 189 s) |
| `c7i-flex.large`, second run (warm Go cache) | 4 GB | ✅ | **219 s** (Terratest: 4 s) |

Monthly cost for a team of 5 developers (about 3,300 pipeline minutes per month):

| Option | Cost per month |
|---|---|
| GitHub-hosted, private repo ($0.006/min, minus the included $12/$18) | ≈ $8 (Free plan) / ≈ $2 (Team plan) |
| GitHub-hosted, public repo | $0 |
| Self-hosted `c7i-flex.large`, 24/7 | ≈ $72 + maintenance |
| Self-hosted `c7i-flex.large`, working hours only | ≈ $22 + maintenance |

**Conclusion:** at this team size, GitHub-hosted runners are cheaper. The self-hosted runner is faster once its caches are warm (219 s vs 330 s per run), and it becomes cheaper above about 12,000 minutes per month (around 18 developers with this pipeline).
