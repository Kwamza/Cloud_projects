# Project: The Secure Corporate Vault

Terraform project provisioning a single S3 bucket shared by two departments — HR and Engineering — where each department can only ever see and touch its own data, enforced entirely through IAM policy (not separate buckets, not ACLs).

## Why this exists

Two teams, one bucket, zero trust between them. HR uploads payroll files, Engineering uploads build logs, and neither should be able to list, read, or write into the other's space — even though they're sitting in the same S3 bucket under different key prefixes. This project demonstrates:

- S3 "folder" structure via key prefixes (S3 has no real directories)
- IAM least-privilege scoping at both the bucket level (`ListBucket` + `s3:prefix` condition) and the object level (resource ARN path)
- IAM groups/users as the access pattern instead of root or ad-hoc permissions
- An S3 Lifecycle rule to auto-transition aging logs to cheaper storage

## Architecture

```
secure-company-vault-<random>/
├── hr-department/            <- HR-Group read/write only
└── engineering-department/   <- Eng-Group read/write only
                                  + lifecycle: Standard -> Glacier after 14 days
```

| Identity  | Group      | Can access             | Cannot access           |
|-----------|-----------|-------------------------|--------------------------|
| `hr-user`  | HR-Group  | `hr-department/*`        | `engineering-department/*` |
| `eng-user` | Eng-Group | `engineering-department/*` | `hr-department/*`         |

Both groups get `ListBucket` on the bucket, but scoped with an `s3:prefix` condition — so even *listing* the other department's folder returns `AccessDenied`, not just reading/writing into it.

## Repo structure

```
.
├── versions.tf     # Terraform + provider requirements (aws, random)
├── variables.tf    # region, bucket prefix, department prefixes
├── s3.tf           # bucket, public access block, versioning, folder markers
├── iam.tf          # groups, users, group membership, access keys, console logins
├── policies.tf     # per-group IAM policies (the core of the project)
├── lifecycle.tf    # Glacier transition rule for engineering-department/
└── outputs.tf       # bucket name + user credentials (sensitive)
```

## Prerequisites

- Terraform >= 1.5
- AWS CLI configured with an account that has admin/IAM permissions (your own user — never root)
- An AWS account (region used throughout: `us-east-1`)

## Quick start

```powershell
terraform init
terraform plan
terraform apply
```

Retrieve generated credentials:

```powershell
terraform output              # bucket name, access key IDs
terraform output -raw hr_user_secret_access_key
terraform output -raw eng_user_secret_access_key
terraform output -raw hr_user_console_password
terraform output -raw eng_user_console_password
```

Configure CLI profiles for each test identity:

```powershell
aws configure --profile hr-user
aws configure --profile eng-user
```

## Testing the wall

### Via CLI

```powershell
# HR writes to its own folder -> succeeds
"payroll test" > payroll.csv
aws s3 cp payroll.csv s3://<BUCKET_NAME>/hr-department/ --profile hr-user

# Eng writes to its own folder -> succeeds
"build log test" > build.log
aws s3 cp build.log s3://<BUCKET_NAME>/engineering-department/ --profile eng-user

# HR tries to list engineering -> AccessDenied (ListBucket blocked by prefix condition)
aws s3 ls s3://<BUCKET_NAME>/engineering-department/ --profile hr-user

# HR tries to read a known engineering object -> AccessDenied (403, not 404)
aws s3 cp s3://<BUCKET_NAME>/engineering-department/build.log . --profile hr-user

# Repeat both denial tests from Eng's side against hr-department/
```

A denied read should come back as `AccessDenied` rather than "does not exist" — S3 checks IAM permissions before object existence, so a 403 confirms the policy is doing real work rather than just leaking the console UI.

### Via Management Console

1. Sign in at `https://<ACCOUNT_ID>.signin.aws.amazon.com/console` as `hr-user` (or `eng-user`), using the generated password — you'll be forced to reset it on first login.
2. The S3 landing page may show empty/erroring, since neither group is granted `s3:ListAllMyBuckets`. Jump straight to the bucket instead:
   ```
   https://s3.console.aws.amazon.com/s3/buckets/<BUCKET_NAME>?region=us-east-1
   ```
3. Confirm you can browse/upload inside your own department folder.
4. Manually edit the URL's `prefix=` parameter to point at the other department's folder — expect a red **Access Denied** banner.

## Cost optimization

`engineering-department/` has a lifecycle rule transitioning objects to **S3 Glacier Flexible Retrieval** (`storage_class = "GLACIER"`) after 14 days. `hr-department/` is untouched by this rule — payroll files stay in Standard.

Note for production use: Glacier has a 90-day minimum storage duration charge, and per-object transition overhead can make it uneconomical for many small files — the 14-day window here is for demonstrating the mechanism, not a cost-optimal production value.

## Security notes

- No root account used anywhere — all access is through IAM users in groups.
- `aws_s3_bucket_public_access_block` blocks all public access at the bucket level.
- Access keys and console passwords are marked `sensitive` in Terraform outputs but are still stored in plaintext in `terraform.tfstate`. Do not commit state to version control; use a remote encrypted backend for anything beyond a personal lab.
- These IAM users are throwaway test identities. Recommended cleanup after testing:
  ```powershell
  terraform destroy
  ```

## Key takeaway

S3 has no real folders — only key prefixes. Object-level permissions (`GetObject`/`PutObject`) scope via the resource ARN path, but bucket-level permissions (`ListBucket`) scope via an `s3:prefix` condition on the bare bucket ARN. Missing that second piece is the most common way "prefix-based isolation" silently fails in the real world.
