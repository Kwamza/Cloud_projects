# ShopSwift — AWS Project 2: Storage & Database Architecture

A hands-on Terraform build of the full data platform for a fictional e-commerce
site, **ShopSwift**. The project provisions and *demonstrates* five AWS data
services, choosing each one by matching it to a specific business requirement —
and proving the fit by exercising each service's real behaviour and constraints.

Region: `us-east-1` · IaC: Terraform (AWS provider `~> 6.0`) · OS: Amazon Linux 2023 · DB: PostgreSQL 16

---

## The scenario & the mapping

| # | Requirement | Service | Why |
|---|-------------|---------|-----|
| 1 | Millions of product images, served globally, cheap & durable | **S3** | Object storage, 11 nines, lifecycle → Glacier |
| 2 | OS, logs, swap for the app instance — fast local disk | **EBS** | Block storage, one instance, one AZ |
| 3 | Shared docs/config read & written by many instances | **EFS** | Managed NFS, multi-AZ, many instances |
| 4 | Live carts & sessions, flexible shape, Black Friday scale | **DynamoDB** | NoSQL, flexible schema, auto-scale, ms latency |
| 5 | Checkout & orders — payments, inventory, integrity | **RDS PostgreSQL** | Relational, strict schema, ACID, foreign keys |

Full reasoning is in `DATA_STORE_DECISIONS.md`.

---

## Architecture

```
   +------------ Amazon S3 (regional) --------------+
   | shopswift-media-<rand>  versioning + lifecycle |
   | (CloudFront CDN pending account verification)  |
   +------------------------------------------------+

   us-east-1a                              us-east-1b
 +--------------------+                +--------------------+
 | EC2 shopswift-app  |                | EC2 shopswift-app-b|
 |  - root vol (EBS)  |                |  - root vol (EBS)  |
 |  - logs vol (EBS)  |                |                    |
 |    /var/log/...    |                |                    |
 +---------+----------+                +---------+----------+
           |  mount target (1a)                 | mount target (1b)
           +---------------+--------------------+
                           v
              +----------- EFS (regional) -----------+
              | shared file system -> /mnt/shared     |
              +---------------------------------------+

   App tier (above) --reaches--> DynamoDB (carts/sessions, outside VPC)
                     --reaches--> RDS PostgreSQL (orders, inside VPC, 1a+1b)
                                  password in AWS Secrets Manager
```

---

## File layout

| File | Purpose |
|------|---------|
| `versions.tf` | Terraform & provider pinning (`aws ~> 6.0`, `random ~> 3.6`) |
| `network.tf` | Default-VPC lookups (AZ a + b), app security group |
| `iam.tf` | EC2 role + instance profile for SSM |
| `ec2.tf` | AMI lookup, both instances, EBS logs volume + attachment |
| `efs.tf` | EFS file system, NFS SG, mount target per AZ |
| `s3.tf` | Media bucket, versioning, public-access block, lifecycle |
| `cloudfront.tf` | CDN + OAC (BLOCKED pending AWS account verification) |
| `dynamodb.tf` | Carts table — on-demand billing, TTL, PITR |
| `rds.tf` | DB subnet group, RDS SG, PostgreSQL instance |
| `outputs.tf` | Bucket, instances, EFS id, DynamoDB table, DB endpoint + secret ARN |

---

## Deploy

```powershell
cd C:\Users\Kwamz\Desktop\Cloud_projects\ShopSwift
terraform init
terraform plan
terraform apply
```

`apply` is slow on two resources — **RDS (5–10 min)** and **CloudFront (5–15
min)**. That's normal provisioning time, not a hang.

### Connect to an instance (SSM, no SSH keys)
```powershell
aws ssm start-session --target <instance-id> --region us-east-1
```

### Retrieve the RDS password (never stored in code/state)
```powershell
$secretArn = terraform output -raw orders_db_secret_arn
aws secretsmanager get-secret-value --secret-id $secretArn `
  --region us-east-1 --query "SecretString" --output text
```

---

## What each service proved (not just configured)

**S3** — versioned media bucket with a lifecycle rule tiering `products/` objects
to STANDARD_IA (30d) then GLACIER (90d). Bucket is fully private; the intended
public access path is CloudFront + OAC (see CloudFront note below).

**EBS** — a separate logs volume, created in the instance's AZ (it *must* match),
attached to one instance. Appears as `/dev/nvme1n1` on Nitro (not the requested
`/dev/xvdf`), formatted XFS, mounted at `/var/log/shopswift`, made reboot-safe by
UUID + `nofail` in `/etc/fstab`. Single-instance, single-AZ — by design.

**EFS** — one regional file system, a mount target per AZ. Both instances (1a and
1b) mounted the same share at `/mnt/shared`; a file written on one appeared
instantly on the other. The exact cross-AZ sharing EBS cannot do.

**DynamoDB** — carts table with only the partition key declared. Stored two carts
of genuinely different shapes (one with `size`+`expires_at`, one with
`promo_code`) in the same table with no schema change. On-demand billing = Black
Friday scaling with zero capacity planning. TTL auto-expires sessions.

**RDS PostgreSQL** — `users -> orders -> order_items` with enforced foreign keys
and CHECK constraints. The database **rejected** an order for a non-existent user
and a zero-quantity line item — integrity defended at the data layer, the thing
DynamoDB won't do. Master password generated by RDS and stored in Secrets
Manager via `manage_master_user_password = true`; never in code or state.

---

## CloudFront: pending account verification

The `cloudfront.tf` config is correct but did not deploy — AWS returned:

```
AccessDenied: Your account must be verified before you can add new
CloudFront resources.
```

This is an **account-level gate** (fraud prevention on newer accounts), not a
config error. To enable: open an AWS Support case requesting CloudFront
verification, include the error + RequestID, wait for confirmation (hours–1 day),
then re-add `cloudfront.tf` and `terraform apply`. Until then the S3 requirement
is functionally met (durable, lifecycle-managed); the CDN is the polish layer.

---

## Security choices (MSP / POPIA-minded)

- **S3 fully private** — public access blocked; serve via CloudFront, never a
  public bucket.
- **SSM over SSH** — no key pairs, no inbound ports; app SG is egress-only.
- **Identity-based DB access** — RDS SG allows 5432 only from the app SG, not a
  CIDR. `publicly_accessible = false` — the DB has no internet address.
- **No plaintext credentials** — RDS password lives in Secrets Manager, fetched
  on demand; nothing sensitive in `.tf` or `terraform.tfstate`.

---

## Tear-down

```powershell
terraform destroy
```

Removes everything. If the S3 bucket has objects, empty it first or add
`force_destroy = true` before destroying. RDS uses `skip_final_snapshot = true`
for clean demo teardown — in production you'd keep a final snapshot and turn on
`deletion_protection`.

---

## Cost note

`t3.micro` / `db.t3.micro` are free-tier eligible, but **RDS, EFS, and the second
EC2 instance accrue charges while running**, and DynamoDB PITR adds a small cost.
Run `terraform destroy` when you finish practising.

---

## Production gaps (deliberately simplified for learning)

This is a learning build. For real deployment you'd add: `multi_az = true` on RDS
for failover, automated RDS backups + final snapshot, an Auto Scaling Group +
ALB in front of the app tier (from project 1), CloudFront once verified, VPC
endpoints so SSM/Secrets Manager traffic stays off the public internet, and
least-privilege IAM beyond the SSM managed policy.
