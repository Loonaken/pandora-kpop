# Deploying pandora-kpop to AWS: step-by-step guide

This guide assumes you have never deployed to AWS before. Follow it top to bottom.
Everything that creates AWS resources is written as code (Terraform) in [`infra/`](../infra),
and every push to `main` deploys automatically with GitHub Actions.

## What you are building

```
                         ┌──────────────────────── AWS (Tokyo, ap-northeast-1) ───────────────────────┐
 Visitor ──HTTPS──▶ CloudFront ──HTTP (CloudFront IPs only)──▶ EC2 (Docker: Laravel + Apache)          │
                     │  │                                         │            │                       │
                     │  └── /storage/* ──▶ S3 (uploaded images) ◀─┘ (IAM role) └──▶ RDS MySQL (private) │
                     │                                                                                  │
 git push ─▶ GitHub Actions ─(OIDC, no keys)─▶ ECR (images) ─▶ SSM Run Command ─▶ EC2 pulls & restarts  │
                                                                                                        ┘
```

| Piece | AWS service | Why |
|---|---|---|
| Web server | **EC2** (t3.micro, Amazon Linux 2023, Docker) | Runs the Laravel container |
| Database | **RDS for MySQL** (db.t4g.micro, private subnet) | Managed MySQL with backups; not reachable from the internet |
| Image uploads | **S3** (private bucket) | Admin uploads go here instead of the server's disk |
| HTTPS + CDN | **CloudFront** | Free HTTPS certificate, caches images and CSS/JS, hides the server |
| Docker images | **ECR** | Private registry the server pulls from |
| Secrets/config | **SSM Parameter Store** | `APP_KEY`, DB password etc. never go into Git |
| Network | **VPC**, public + private subnets, security groups | Only CloudFront can reach EC2; only EC2 can reach RDS |
| CI/CD | **GitHub Actions + IAM OIDC** | Deploy on push with short-lived credentials |
| Server access | **SSM Session Manager** | No SSH keys and no open port 22 |
| Everything above | **Terraform** | Whole environment is reproducible and deletable with one command |

### Cost

Roughly **US$30–40 per month** in Tokyo if left running (RDS ~$20, EC2 ~$10, public IPv4 ~$4, the rest is cents).
New AWS accounts get free credits that cover this for several months. Step 1 sets up an email alert, and
step 9 shows how to delete everything in one command when you're done showing it.

---

## Step 1: Prepare your AWS account (console, ~15 min)

1. Create an account at <https://aws.amazon.com/> if you don't have one.
2. Sign in as the **root user**, open **IAM**, and turn on **MFA** for the root user.
3. Still in IAM, create a user for daily work (don't use root day to day):
   - **Users → Create user**, name e.g. `ken-admin`, tick **Provide user access to the AWS Management Console**.
   - Permissions: **Attach policies directly → AdministratorAccess**.
   - Enable MFA for this user too, then sign out and sign back in as `ken-admin`.
4. In the top-right region menu choose **Asia Pacific (Tokyo) ap-northeast-1**.

## Step 2: Open CloudShell and install Terraform (~5 min)

CloudShell is a terminal inside the AWS console that is already logged in as you, so you don't need
access keys on your PC. Click the **`>_` icon** in the console's top bar, then run:

```bash
# Install Terraform into your home folder (CloudShell keeps it between sessions)
mkdir -p ~/bin && cd ~/bin
curl -sLo tf.zip https://releases.hashicorp.com/terraform/1.9.8/terraform_1.9.8_linux_amd64.zip
unzip -o tf.zip terraform && rm tf.zip
export PATH=$HOME/bin:$PATH

# CloudShell's home folder is only 1 GB and the AWS provider plugin is bigger,
# so keep Terraform's plugin cache in /tmp (your state file stays in your home folder)
echo 'export TF_DATA_DIR=/tmp/tfdata' >> ~/.bashrc
export TF_DATA_DIR=/tmp/tfdata
cd ~
terraform -version
```

> `/tmp` is cleared when CloudShell restarts. If you come back later and Terraform complains about
> missing plugins, run `terraform init` again in the `infra` folder.

## Step 3: Create the AWS resources with Terraform (~15 min, mostly waiting for RDS)

```bash
git clone https://github.com/Loonaken/pandora-kpop.git   # or your fork
cd pandora-kpop/infra
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars        # set github_repository and budget_alert_email, then Ctrl+O, Enter, Ctrl+X
terraform init               # downloads the AWS provider
terraform plan               # shows what will be created (about 60 resources). Read it!
terraform apply              # type "yes"
```

When it finishes it prints `site_url` and `github_variables`. Keep this tab open.

> Terraform remembers what it created in `terraform.tfstate` inside this CloudShell folder. Don't delete
> the folder. (A good "next step" to mention in interviews: move the state to an S3 backend.)

If you set `budget_alert_email`, AWS sends you a confirmation email; click the link in it.

## Step 4: Connect GitHub to AWS (~3 min)

In GitHub open the repo → **Settings → Secrets and variables → Actions → Variables tab → New repository variable**,
and add each value from the `github_variables` output:

| Name | Example |
|---|---|
| `AWS_ROLE_ARN` | `arn:aws:iam::123456789012:role/pandora-kpop-github-deploy` |
| `AWS_REGION` | `ap-northeast-1` |
| `ECR_REPOSITORY` | `pandora-kpop` |
| `S3_MEDIA_BUCKET` | `pandora-kpop-media-1a2b3c4d` |
| `EC2_INSTANCE_ID` | `i-0123456789abcdef0` |

These are not secrets (they're useless without your AWS login), so **Variables** is correct.
There are **no AWS access keys** in GitHub: the workflow uses OIDC.

## Step 5: First deploy (~5 min)

GitHub → **Actions → Deploy to AWS → Run workflow** (branch `main`). It will:

1. Build the Docker image and push it to ECR.
2. Upload the sample K-pop images to S3.
3. Ask the EC2 server (via SSM) to run `/opt/app/deploy.sh`, which pulls the image, loads settings
   from Parameter Store, starts the container, and runs database migrations.

From now on, every push to `main` does this automatically.

## Step 6: Load the sample data (one time)

1. AWS console → **EC2 → Instances** → select `pandora-kpop-web` → **Connect → Session Manager → Connect**.
2. In the browser terminal:

   ```bash
   sudo docker exec app php artisan db:seed --force
   ```

3. Back in CloudShell, get the admin password:

   ```bash
   terraform output -raw admin_password; echo
   ```

## Step 7: Open your site 🎉

- Site: the `site_url` output, e.g. `https://d1234abcd.cloudfront.net`
- Admin: `<site_url>/admin/login`, email `test@test.com`, password from step 6.
  (The sample *user* accounts still use `password123`; they're demo accounts.)

Put this URL in the README and on your CV.

## Step 8: Troubleshooting

| Symptom | Where to look |
|---|---|
| Workflow skipped | Step 4 variables missing (`AWS_ROLE_ARN` must be set) |
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | `github_repository` in `terraform.tfvars` doesn't match the repo running the workflow; fix it and `terraform apply` |
| Deploy step fails | The workflow log prints the server's output; or connect with Session Manager and run `sudo docker logs app` |
| 502/504 from CloudFront | Container not running: Session Manager → `sudo docker ps -a`, `sudo docker logs app` |
| Images don't show | Check the S3 bucket has `storage/songs/...` objects |
| `no space left on device` during `terraform init` | `rm -rf .terraform`, `export TF_DATA_DIR=/tmp/tfdata`, then `terraform init` again (see step 2) |
| `EntityAlreadyExists` for the OIDC provider | Set `create_github_oidc_provider = false` in `terraform.tfvars` |

## Step 9: Delete everything (stop all charges)

```bash
cd ~/pandora-kpop/infra
terraform destroy   # type "yes"
```

You can recreate it later with `terraform apply` plus steps 4–6.

---

## Talking about this in interviews

- **Infrastructure as Code:** the whole environment (VPC, EC2, RDS, S3, CloudFront, ECR, IAM) is Terraform; I can rebuild or destroy it in minutes.
- **CI/CD:** GitHub Actions builds a Docker image, pushes to ECR, and deploys via SSM Run Command on every push to `main`.
- **Security:** GitHub → AWS uses OIDC (no long-lived keys); least-privilege IAM roles; RDS in private subnets; EC2 only reachable from CloudFront's IP ranges; no SSH; secrets in SSM Parameter Store as SecureString; IMDSv2 enforced; encrypted EBS/RDS.
- **App changes for the cloud:** made Laravel stateless enough for containers (images on S3, logs to stderr, config from env), trusted CloudFront as a proxy and forced HTTPS URLs.
- **What I'd do next:** remote Terraform state in S3, an ALB + Auto Scaling or ECS Fargate for zero-downtime deploys, a custom domain with Route 53 + ACM, CloudWatch alarms, and Multi-AZ RDS.
