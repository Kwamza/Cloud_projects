# ShopSwift — Part 1 Debugging Log

A record of every failure hit while building the storage tier, the symptom, the
*actual* root cause (not the first guess), and the fix. The pattern worth
remembering: same symptom, different root cause every time.

---

## 1. EC2 won't launch — `Unsupported` instance type in AZ

**Symptom**
```
Error: creating EC2 Instance: ... api error Unsupported: Your requested
instance type (t3.micro) is not supported in your requested Availability
Zone (us-east-1e).
```

**Root cause**
`element(tolist(data.aws_subnets.default.ids), 0)` happened to return the
default subnet in `us-east-1e`. That AZ is one of the oldest in the region and
does not support newer instance families like `t3`.

**Fix**
Pin the subnet lookup to a known-good AZ with an `availability-zone` filter on
the `aws_subnets` data source:
```hcl
filter {
  name   = "availability-zone"
  values = ["us-east-1a"]
}
```
Because the EBS volume reads its AZ from the selected subnet, fixing the subnet
fixed the volume placement too.

**Lesson**
Don't hard-code AZs in real work — but the moment you bind EBS to an instance,
you own the responsibility of making both agree on the AZ.

---

## 2. SSM: `TargetNotConnected` / instance never registers

**Symptom**
```
An error occurred (TargetNotConnected) when calling the StartSession
operation: i-... is not connected.
```
`aws ssm describe-instance-information` returned an empty list.

**Investigation (ruled out, in order)**
- IAM instance profile attached? ✅ `shopswift-ec2-ssm-profile` present
- Public IP assigned? ✅ `18.207.111.236`
- Subnet routes to internet? ✅ `0.0.0.0/0 -> igw-...` active
- Egress security group? ✅ all outbound allowed

All four usual suspects were fine, which pointed somewhere new: the agent
wasn't on the box at all.

**Root cause**
The AMI filter `al2023-ami-*-x86_64` also matches the **minimal** variant
(`al2023-ami-minimal-...`). With `most_recent = true`, a minimal image was
selected. **The AL2023 minimal AMI ships without the SSM agent pre-installed**,
so the instance could never register no matter how perfect the IAM/networking.

**Fix**
Tighten the name filter so only the standard image matches:
```hcl
values = ["al2023-ami-2023.*-x86_64"]   # excludes "minimal"
```
Changing the AMI forces instance replacement — Terraform destroyed and
recreated it, re-attaching the logs volume automatically.

**Lesson**
"The infrastructure is perfect but the image is wrong" is a real failure mode.
When every connectivity check passes and SSM still won't connect, suspect the
AMI before anything else.

---

## 3. EBS volume invisible as `/dev/xvdf`

**Symptom**
Terraform requested `device_name = "/dev/xvdf"`, but `lsblk` on the instance
showed no `xvdf` — only `nvme0n1` (root) and `nvme1n1` (the logs volume).

**Root cause**
On Nitro-based instances (`t3`, `m5`, `c5`, and newer) EBS volumes attach over
**NVMe**. The kernel names them `nvme0n1`, `nvme1n1`, ... in attach order and
ignores the `/dev/xvdf` name, which becomes only a hint.

**Fix**
Identify the real device from `lsblk` (the 5 GB disk with no partitions /
mountpoint = the logs volume) and operate on `/dev/nvme1n1`.

**Lesson**
Never hard-code `/dev/xvdf` in mount scripts — it works on older instance types
and silently breaks on Nitro.

---

## 4. fstab device-name trap (prevented, not hit)

**Risk**
A naive `/etc/fstab` entry using `/dev/nvme1n1` would break if NVMe attach order
ever changes (e.g. after adding another volume), dropping the box into
emergency mode at boot.

**Fix**
Mount by the volume's **UUID** (which never changes), and add `nofail` so a
missing volume doesn't block boot:
```
UUID=<uuid>  /var/log/shopswift  xfs  defaults,nofail  0  2
```
Tested safely with `umount` + `mount -a` (no reboot required).

**Lesson**
UUID + `nofail` is the difference between a robust mount and a 2 a.m. callout.

---

## 5. CloudFront — `AccessDenied: account must be verified`

**Symptom**
```
Error: creating CloudFront Distribution: ... StatusCode: 403,
AccessDenied: Your account must be verified before you can add new
CloudFront resources.
```

**Root cause**
Not a Terraform/config issue — an **account-level gate**. AWS withholds
CloudFront from newer accounts (or first-time CloudFront use) as fraud
prevention until they manually verify the account.

**Fix**
Two options:
- **A:** Open an AWS Support case requesting CloudFront verification, include the
  error + RequestID, wait (hours–1 day), then re-apply.
- **B (taken):** Comment out `cloudfront.tf` + its outputs and proceed — the S3
  requirement is functionally met without the CDN. Re-add later once verified.

**Lesson**
Not every `AccessDenied` is an IAM problem. Some AWS services are gated at the
account level; the fix is a support request, not a policy change.

---

## 6. PowerShell + psql endpoint / password handling

**Symptoms & gotchas (prevented)**
- `terraform output orders_db_endpoint` includes a trailing `:5432`. `psql -h`
  wants the host only — strip `:5432` or pass `-p 5432` separately.
- Passing the password as a CLI argument leaks it into shell history. Use the
  `PGPASSWORD` environment variable instead.
- Inline JSON for `aws dynamodb` items gets mangled by PowerShell quoting — feed
  items from `file://*.json` instead (cleaner and scriptable).

**Lesson**
On Windows/PowerShell, prefer files over inline JSON, and env vars over
command-line secrets. Same class of issue as the project-1 `Invoke-WebRequest`
byte-array surprise — the shell is part of the system you're debugging.

---

## Reusable pre-flight checklist for "SSM won't connect"

1. `aws ssm describe-instance-information` — is the instance listed?
2. IAM instance profile attached? (`AmazonSSMManagedInstanceCore`)
3. Public IP present (or VPC endpoints / NAT for private subnets)?
4. Subnet route table has `0.0.0.0/0 -> igw-...`?
5. Security group allows all egress?
6. **Is the AMI the standard image, not `minimal`?**  ← the one people miss
7. Still stuck after a reboot? Suspect the agent / image, not the network.
