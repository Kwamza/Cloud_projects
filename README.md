# AWS + Terraform Tutorial — Build & Debugging Log

A record of building a three-tier AWS architecture (ALB → EC2 → NAT) with
Terraform, deployed from VS Code, including every issue hit along the way.

## Architecture built

```
Internet
   |
Internet Gateway
   |
Application Load Balancer  (public subnets, 2 AZs)
   |
2x EC2 instances running Node.js  (private subnets, 2 AZs)
   |
NAT Gateway (outbound only, lives in public subnet)
```

**Resources created:** 1 VPC, 4 subnets (2 public, 2 private), 1 Internet
Gateway, 1 NAT Gateway + Elastic IP, 2 route tables + associations, 2
security groups, 1 IAM role + instance profile (for SSM), 2 EC2 instances,
1 Application Load Balancer, 1 target group + attachments, 1 listener.

---

## Setup steps

1. **AWS CLI configured with an IAM user, not root.** Root accounts should
   never have access keys generated for them — an IAM user (with
   `AdministratorAccess` for learning purposes) is the standard, safer
   approach.
2. **Region chosen: `us-east-1`**, not `af-south-1` (Cape Town) — cheaper
   and better-documented for learning purposes, despite being further from
   South Africa. Real client deployments later should consider `af-south-1`
   for latency and potential data-residency reasons.
3. **VS Code set up** with the HashiCorp Terraform extension and AWS
   Toolkit extension, plus a `.vscode/settings.json` for format-on-save.
4. **Terraform installed manually** on Windows after `choco install
   terraform` didn't work — downloaded the binary directly and added it to
   PATH (avoids the Chocolatey dependency entirely).

---

## Issues encountered, in order

### 1. ALB requires subnets in 2+ Availability Zones
**Symptom:** caught before applying, while reviewing the design.
**Cause:** only one public subnet existed (`us-east-1a`); ALBs require
subnets across at least two AZs.
**Fix:** added a second public subnet (`public2`) in `us-east-1b`, plus its
own route table association.

### 2. Both EC2 instances in the same AZ (availability gap)
**Symptom:** caught proactively, not an error — a design review question.
**Cause:** a single private subnet meant both instances shared one AZ; an
AZ outage would take down both at once.
**Fix:** added a second private subnet (`private2`) in the opposite AZ from
`private`, and used a ternary (`count.index == 0 ? ... : ...`) in the EC2
resource to split instances across both.

### 3. `502 Bad Gateway` after first successful `apply`
**Symptom:** ALB URL returned `502 Bad Gateway` in the browser.
**Diagnosis path:**
   - `aws elbv2 describe-target-health` → both targets `unhealthy`,
     reason `Target.FailedHealthChecks`.
   - Attempted to inspect the instance via SSM Session Manager — but the
     EC2 instances had no IAM role at all, so SSM had no permissions to
     connect.
**Root cause (part 1):** no IAM role/instance profile was attached to the
EC2 instances, so SSM couldn't manage them.
**Fix:** added an `aws_iam_role` with the `AmazonSSMManagedInstanceCore`
policy, an `aws_iam_instance_profile`, and attached it via
`iam_instance_profile` on the EC2 resource.

### 4. SSM still wouldn't connect after the IAM role was added
**Symptom:** `aws ssm describe-instance-information` returned nothing —
instances never registered with SSM.
**Diagnosis path:** checked the private route table directly —
`aws ec2 describe-route-tables` showed only a local route, no route to
the internet.
**Root cause (part 2):** the private subnets had **no route to the
internet at all**. SSM agent needs outbound HTTPS to register; without a
NAT Gateway (or any internet route), it's unreachable in both directions —
not just inbound-protected as intended, but also unable to dial out.
This same lack of internet access meant `yum install -y nodejs` in the
`user_data` script had silently failed too.
**Fix:** added a NAT Gateway (with its Elastic IP) in the public subnet,
a new private route table routing `0.0.0.0/0` through the NAT Gateway, and
associated both private subnets with it.
**Cost note:** NAT Gateways are not free-tier eligible — roughly
$0.045/hour plus data processing charges, even idle.

### 5. Still unhealthy after the NAT Gateway was added
**Symptom:** `aws ssm describe-instance-information` still returned
nothing immediately after the NAT Gateway came up.
**Root cause:** the *existing* EC2 instances had already run their
`user_data` script (and failed) before the NAT Gateway existed.
`user_data` only executes once, on first boot — fixing network
connectivity afterward doesn't make it retroactively re-run. The SSM
agent had also already exhausted its registration attempts on those
instances.
**Fix:** `terraform apply -replace="aws_instance.app[0]"
-replace="aws_instance.app[1]"` to force clean recreation, so the new
instances would boot with networking already in place.
**Result:** both instances registered with SSM within ~2 minutes.

### 6. Session Manager plugin missing locally
**Symptom:** `aws ssm start-session` failed with
`SessionManagerPlugin is not found`.
**Cause:** `aws ssm start-session` requires a separate local plugin beyond
the AWS CLI itself.
**Fix:** installed the Session Manager plugin for Windows, then restarted
the terminal (PATH changes don't apply to already-open terminal sessions —
same issue hit earlier with Terraform's manual install).

### 7. Verified the app was actually working
Once inside the instance via SSM:
   - `cloud-init-output.log` showed `nodejs` installing successfully
   - `which node` → `/usr/bin/node`
   - `sudo ss -tlnp | grep 3000` → confirmed something listening on port
     3000

Re-checked ALB target health → both targets `healthy`. Hit the ALB URL in
a browser → app responded correctly.

### 8. Load balancing appeared not to be alternating (browser test)
**Symptom:** refreshing the ALB URL in a browser kept returning the same
instance hostname every time.
**Cause:** browser connection reuse (keep-alive) — repeated refreshes
were going out over the same TCP connection, which the ALB had already
pinned to one target, rather than opening fresh connections each time.
**Diagnosis:** tested with repeated CLI requests instead of a browser to
force fresh connections each time.

### 9. PowerShell garbled the CLI test output
**Symptom:** a `-replace` based PowerShell one-liner intended to strip
"Hello from instance " from the response printed small numbers (e.g. `45`,
`48`, `49`) instead of hostnames.
**Cause:** `Invoke-WebRequest`'s `.Content` was being treated as a byte
array in that pipeline, so `-replace` was operating on individual byte
values rather than the decoded string — the numbers were raw byte/ASCII
values, not meaningful output.
**Fix:** explicitly decoded the response as UTF-8
(`[System.Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())`),
and alternatively used `curl.exe` (explicitly `.exe`, since PowerShell's
bare `curl` is aliased to `Invoke-WebRequest`) for more predictable output.
**Result:** six requests in a row alternated cleanly between
`ip-10-0-2-113.ec2.internal` and `ip-10-0-4-107.ec2.internal`, confirming
the load balancer was working correctly all along.

---

## Key lessons

- **Private subnets have zero internet access by default** — not
  "restricted," literally none. A NAT Gateway (or VPC endpoints, for
  specific AWS services) is required for any outbound internet access.
- **IAM permissions and network routing are separate concerns.** An IAM
  role granting SSM permissions does nothing if there's no network path
  for the SSM agent to actually reach AWS's endpoints.
- **EC2 `user_data` runs once, on first boot, full stop.** Fixing
  infrastructure dependencies after a failed boot does not retroactively
  fix that instance — it has to be replaced (`terraform apply -replace`)
  or rebooted with a re-run mechanism (e.g. cloud-init's `runcmd` with
  idempotent retry logic, outside the scope of this tutorial).
- **Local tooling has its own dependency chain.** SSM via the CLI needs
  the separate Session Manager plugin; Terraform and other binaries
  installed manually need a fresh terminal before PATH changes apply.
- **Browser behavior can be misleading when testing infrastructure.**
  Connection reuse can make a correctly load-balanced backend look broken.
  CLI tools that open fresh connections per request are a more reliable
  test.

## Teardown

```bash
terraform destroy
```

Confirmed with `yes` — all 23 resources (18 original + 5 from the NAT
Gateway addition) removed cleanly, in dependency order.
