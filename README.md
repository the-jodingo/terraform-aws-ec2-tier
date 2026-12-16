# Terraform AWS Three-Tier Web App

Terraform modules that build a classic three-tier web application on AWS:

1. **Web tier:** an internet-facing Application Load Balancer in public subnets
2. **App tier:** an Auto Scaling group of Amazon Linux 2023 instances in private subnets
3. **Data tier:** an RDS for MySQL 8.4 database in isolated subnets with no internet route

Each tier accepts traffic only from the tier in front of it. The instances
have no SSH keys and no public IPs; you reach them with Session Manager. RDS
generates the database password and keeps it in Secrets Manager, so it never
appears in code, variables, or Terraform state.

A small Python app on each instance proves the whole path works: `/` shows
which instance and Availability Zone served the request, and `/db` opens a
TLS connection to MySQL and returns the server version.

![Animated architecture diagram: AWS Three-Tier Web App](docs/images/architecture.svg)

## Architecture

```mermaid
flowchart TB
    user["Browser"] -- "HTTP :80 / HTTPS :443" --> alb

    subgraph vpc["VPC 10.20.0.0/16"]
        igw["Internet gateway"]
        subgraph azA["Availability Zone A"]
            pubA["Public subnet 10.20.0.0/24"]
            appA["App subnet 10.20.10.0/24<br/>EC2 (ASG)"]
            dbA["DB subnet 10.20.20.0/24<br/>RDS MySQL primary"]
        end
        subgraph azB["Availability Zone B"]
            pubB["Public subnet 10.20.1.0/24"]
            appB["App subnet 10.20.11.0/24<br/>EC2 (ASG)"]
            dbB["DB subnet 10.20.21.0/24<br/>(standby if Multi-AZ)"]
        end
        alb["Application Load Balancer<br/>sg-alb: 80, 443 from internet"]
        nat["NAT gateway<br/>(in public subnet A)"]
    end

    alb --- pubA
    alb --- pubB
    alb -- ":80 to sg-app" --> appA
    alb -- ":80 to sg-app" --> appB
    appA -- ":3306 to sg-db, TLS" --> dbA
    appB -- ":3306 to sg-db, TLS" --> dbA
    appA -- "HTTPS out" --> nat
    appB -- "HTTPS out" --> nat
    nat --> igw
    igw --> internet["Internet<br/>packages, Secrets Manager, SSM"]
    alb -. "access logs" .-> s3[("S3 log bucket<br/>SSE-S3, 90-day expiry")]
    vpc -. "rejected traffic" .-> flow[("CloudWatch Logs<br/>VPC flow logs")]
```

What happens on a request to `/db`:

```mermaid
sequenceDiagram
    participant B as Browser
    participant ALB as Load balancer
    participant EC2 as App instance
    participant SM as Secrets Manager
    participant DB as RDS MySQL
    B->>ALB: GET /db
    ALB->>EC2: Forward to a healthy instance (any AZ)
    EC2->>SM: GetSecretValue (first request only, then cached)
    SM-->>EC2: username, password
    EC2->>DB: Connect over TLS, SELECT VERSION(), NOW()
    DB-->>EC2: 8.4.x, server time
    EC2-->>ALB: 200 JSON (instance ID, AZ, MySQL version)
    ALB-->>B: 200 JSON
```

How a change gets to AWS:

```mermaid
flowchart LR
    edit["Edit .tf files"] --> check["make check<br/>fmt · validate · tflint · Checkov"]
    check --> plan["make plan<br/>or Jenkins: Plan stage"]
    plan --> review{"Read the plan"}
    review -- "looks right" --> apply["make apply<br/>or Jenkins: Approve, then Apply"]
    review -- "surprise" --> edit
    apply --> state[("S3 state bucket<br/>versioned, native locking")]
```

## What it creates

| Tier | Resources |
|---|---|
| Network | VPC; public, app, and database subnets in 2 AZs; internet gateway; NAT gateway; route tables (the database route table has no internet route); default security group locked to no rules; VPC flow logs for rejected traffic |
| Security | Three security groups chained ALB → app → database, each rule with a description |
| Web | Application Load Balancer (drops invalid headers, access logs to S3), target group with `/health` checks, HTTP listener, optional HTTPS listener with TLS 1.3 policy and HTTP→HTTPS redirect |
| App | Launch template (latest AL2023, IMDSv2 only, encrypted gp3), Auto Scaling group (2 to 4 instances, ELB health checks, rolling instance refresh), CPU target-tracking policy, instance role with Session Manager and read access to one secret |
| Data | RDS for MySQL 8.4 (`db.t4g.micro`, encrypted gp3, storage autoscaling to 100 GiB, 7-day backups, TLS required, IAM authentication on, error and slow-query logs exported), managed master password in Secrets Manager |
| Logs | S3 bucket for ALB logs (public access blocked, owner-enforced, versioned, TLS-only policy, 90-day expiry) |

## Repository layout

```text
.
├── main.tf, variables.tf, outputs.tf    # root module: wires the five modules together
├── logs.tf                              # S3 bucket for load balancer access logs
├── versions.tf, providers.tf, backend.tf
├── modules/
│   ├── network/      # VPC, subnets, NAT, routes, flow logs
│   ├── security/     # security groups and rules
│   ├── alb/          # load balancer, target group, listeners
│   ├── app/          # launch template, ASG, scaling policy, IAM, user_data.sh.tftpl
│   └── database/     # RDS MySQL, subnet group, parameter group
├── bootstrap/        # one-time: S3 bucket for Terraform state
├── Makefile          # make check / plan / apply / destroy
├── Jenkinsfile       # the same checks, plus plan, approval, apply
├── .checkov.yaml     # reviewed Checkov skips, each with a reason
└── .tflint.hcl
```

## Step-by-step guide

### 1. Install the tools

| Tool | Version | Install on macOS |
|---|---|---|
| Terraform | 1.10 or newer | `brew tap hashicorp/tap && brew install hashicorp/tap/terraform` |
| AWS CLI | v2 | `brew install awscli` |
| Session Manager plugin | latest | `brew install --cask session-manager-plugin` |
| tflint | latest | `brew install tflint` |
| Checkov | latest | `pip3 install checkov` |

### 2. Sign in to AWS

```bash
aws configure            # or: aws sso login --profile <your-profile>
aws sts get-caller-identity
```

The profile needs permission to create VPC, EC2, ELB, Auto Scaling, RDS, IAM
roles, S3, CloudWatch Logs, and Secrets Manager resources.

### 3. Get the code

```bash
git clone https://github.com/the-jodingo/terraform-aws-ec2-tier.git
cd terraform-aws-ec2-tier
```

### 4. Create the state bucket (one time only)

```bash
make bootstrap
```

This creates a versioned, encrypted S3 bucket named
`three-tier-tfstate-<your-account-id>`. Terraform 1.10+ locks state with a
lock file in the same bucket, so no DynamoDB table is needed.

### 5. Point Terraform at the bucket

```bash
cd bootstrap && terraform output -raw backend_hcl > ../backend.hcl && cd ..
cat backend.hcl
```

`backend.hcl` is git-ignored.

### 6. Set your values

```bash
cp terraform.tfvars.example terraform.tfvars
```

The defaults work as they are. Change `aws_region` if you do not use
`us-east-1`, and set `tags.Owner` to your name.

### 7. Initialize and run the checks

```bash
make init
make check
```

`make check` runs `terraform fmt -check`, `terraform validate`, `tflint`, and
Checkov. Fix anything it reports before you plan. After the first `make init`,
commit `.terraform.lock.hcl` so every run uses the same provider versions.

### 8. Plan

```bash
make plan
```

Expect about 56 resources to add and 0 to change or destroy. Read the plan:
check that the database shows `publicly_accessible = false` and the instances
have no public IP.

### 9. Apply

```bash
make apply
terraform output
```

This takes about 15 minutes; RDS is the slowest part. The app instances start
after the database is ready.

### 10. Check that it works

```bash
URL=$(terraform output -raw app_url)
curl "$URL/health"     # ok
curl "$URL/db"         # {"status": "connected", "mysql_version": "8.4.x", ...}
```

Open the URL in a browser and refresh a few times. The instance ID and AZ
change as the load balancer spreads requests across both instances.

If `/db` returns an error for the first minute or two, the instances may still
be installing packages. Check the target group in the EC2 console: both
targets should be **healthy**.

### 11. Connect to an instance without SSH

```bash
ID=$(aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names "$(terraform output -raw asg_name)" \
  --query 'AutoScalingGroups[0].Instances[0].InstanceId' --output text)
aws ssm start-session --target "$ID"
```

On the instance, look at the bootstrap log and the app:

```bash
sudo tail -n 20 /var/log/app-bootstrap.log
systemctl status app
```

### 12. Test self-healing

Terminate one instance:

```bash
aws ec2 terminate-instances --instance-ids "$ID"
```

Keep refreshing the URL: the other instance keeps serving. Within a few
minutes, the Auto Scaling group launches a replacement and the target group
marks it healthy.

### 13. Test scaling (optional)

In a Session Manager session on one instance, burn CPU for 10 minutes:

```bash
sudo dnf install -y stress-ng
stress-ng --cpu 2 --timeout 600s
```

Watch the Auto Scaling group's **Activity** tab: when average CPU stays above
50%, it adds instances (up to 4), and removes them after the load stops.

### 14. Add HTTPS (optional)

1. Request a public certificate in AWS Certificate Manager for a domain you own,
   and validate it with DNS.
2. Set `certificate_arn` in `terraform.tfvars`.
3. Run `make plan` and `make apply`. Port 80 now redirects to 443.
4. Point a CNAME (or Route 53 alias) for your domain at `alb_dns_name`.

### 15. Save proof for your portfolio

Put these screenshots in `docs/` and link them here:

- The browser page showing two different instance IDs after refreshes
- The `/db` JSON response
- The target group with all targets healthy
- The Auto Scaling activity history after the self-healing test
- The output of `make check`

### 16. Tear down

```bash
make destroy
```

The state bucket from step 4 stays, on purpose (`prevent_destroy`). To delete
it too, empty it in the S3 console, remove the `lifecycle` block in
`bootstrap/main.tf`, and run `terraform destroy` in `bootstrap/`.

## Run it from Jenkins

The `Jenkinsfile` runs the same checks as `make check`, then a plan. With
`ACTION=apply`, it stops for a person to read `plan.txt` and approve before it
applies.

1. Install the plugins: Pipeline, Git, Credentials Binding, AWS Credentials,
   Timestamper, Workspace Cleanup.
2. Install `terraform` (1.10+), `tflint`, and `checkov` on the Jenkins agent.
3. Add three credentials:

   | ID | Type | Value |
   |---|---|---|
   | `aws-terraform` | AWS Credentials | An access key for a deploy user (or run the agent on EC2 with an instance role) |
   | `tf-backend-hcl` | Secret file | Your `backend.hcl` |
   | `tf-tfvars` | Secret file | Your `terraform.tfvars` |

4. Create a Pipeline job from SCM that points at this repo and `Jenkinsfile`.
5. Run it with `ACTION=plan` first, then `ACTION=apply`.

## Cost

Approximate us-east-1 list prices while the stack runs:

| Item | Price |
|---|---|
| NAT gateway | about $0.045 per hour, plus data processed |
| Application Load Balancer | about $0.0225 per hour, plus capacity units |
| 2 × t3.micro | about $0.0104 per hour each |
| db.t4g.micro | about $0.016 per hour |
| Public IPv4 addresses (NAT, ALB) | about $0.005 per hour each |

That is roughly **$3 per day**. Some of it may fall under the AWS Free Tier.
Check the AWS pricing pages for your region, and run `make destroy` when you
finish.

## Design decisions

- **Three security groups, chained.** The database accepts MySQL only from
  the app security group, and the app accepts HTTP only from the load
  balancer. Rules reference security groups, not CIDR ranges, so they stay
  correct when instances change.
- **No SSH.** Instances have no key pair and no port 22. Session Manager gives
  shell access through IAM, and every session can be logged.
- **IMDSv2 only, hop limit 1.** Blocks the SSRF technique that steals instance
  credentials through the metadata service.
- **The password never touches Terraform.** `manage_master_user_password`
  makes RDS generate it, store it in Secrets Manager, and rotate it. The app
  reads it at runtime and fetches it again if a rotation makes the cached
  copy fail.
- **TLS to the database is enforced.** The parameter group sets
  `require_secure_transport = 1`, and the app verifies the RDS certificate.
- **The health check does not depend on the database.** `/health` checks only
  the instance, so a database problem does not make the Auto Scaling group
  replace healthy instances in a loop.
- **One NAT gateway by default.** Set `single_nat_gateway = false` for one per
  AZ, which removes the single point of failure at extra cost.
- **Production switches are variables.** `db_multi_az`,
  `db_deletion_protection`, `db_skip_final_snapshot`, and
  `alb_deletion_protection` default to lab values. Each Checkov finding they
  cause is listed with its reason in [`.checkov.yaml`](.checkov.yaml).

## License

MIT — see [LICENSE](LICENSE).
