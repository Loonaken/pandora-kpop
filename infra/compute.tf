# One EC2 server that runs the app's Docker container.
# There is no SSH key: you connect with SSM Session Manager in the AWS console,
# and GitHub Actions deploys through SSM "Run Command".

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_caller_identity" "current" {}

locals {
  ssm_prefix       = "/${var.project_name}/env"
  ssm_mysql_prefix = "/${var.project_name}/mysql"
}

# --- IAM role for the server -------------------------------------------------
data "aws_iam_policy_document" "ec2_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "web" {
  name               = "${var.project_name}-web"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

resource "aws_iam_role_policy_attachment" "web_ssm" {
  role       = aws_iam_role.web.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "web_ecr" {
  role       = aws_iam_role.web.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

data "aws_iam_policy_document" "web" {
  statement {
    sid       = "ReadAppConfig"
    actions   = ["ssm:GetParametersByPath", "ssm:GetParameters", "ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.project_name}/*"]
  }

  statement {
    sid       = "UploadBackups"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.backups.arn}/*"]
  }

  statement {
    sid       = "MediaBucketList"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.media.arn]
  }

  statement {
    sid       = "MediaBucketObjects"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.media.arn}/*"]
  }
}

resource "aws_iam_role_policy" "web" {
  name   = "app"
  role   = aws_iam_role.web.id
  policy = data.aws_iam_policy_document.web.json
}

resource "aws_iam_instance_profile" "web" {
  name = "${var.project_name}-web"
  role = aws_iam_role.web.name
}

# --- The server ----------------------------------------------------------------
resource "aws_instance" "web" {
  ami                    = data.aws_ssm_parameter.al2023_ami.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.web.name

  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    region           = var.aws_region
    ecr_url          = aws_ecr_repository.app.repository_url
    ssm_prefix       = local.ssm_prefix
    ssm_mysql_prefix = local.ssm_mysql_prefix
    data_volume_id   = replace(aws_ebs_volume.mysql_data.id, "-", "")
    backup_bucket    = aws_s3_bucket.backups.bucket
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required" # IMDSv2 only
    # 2 hops so the Docker container can use the server's IAM role (for S3).
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }

  lifecycle {
    ignore_changes = [ami] # don't rebuild the server every time AWS ships a new AMI
  }

  tags = { Name = "${var.project_name}-web" }
}

# Fixed public address, so CloudFront always knows where the server is.
resource "aws_eip" "web" {
  domain   = "vpc"
  instance = aws_instance.web.id
  tags     = { Name = "${var.project_name}-web" }
}

# --- App settings (become the container's environment variables) -------------
resource "random_id" "app_key" {
  byte_length = 32
}

resource "random_password" "admin" {
  length  = 20
  special = false
}

locals {
  site_url = "https://${aws_cloudfront_distribution.main.domain_name}"

  app_env = {
    APP_NAME              = "Pandora_Kpop"
    APP_ENV               = "production"
    APP_DEBUG             = "false"
    APP_URL               = local.site_url
    LOG_CHANNEL           = "stderr"
    DB_CONNECTION         = "mysql"
    DB_HOST               = "mysql" # the MySQL container's name on the Docker network
    DB_PORT               = "3306"
    DB_DATABASE           = "pandora"
    DB_USERNAME           = "pandora"
    FILESYSTEM_DISK       = "s3"
    AWS_DEFAULT_REGION    = var.aws_region
    AWS_BUCKET            = aws_s3_bucket.media.bucket
    AWS_URL               = local.site_url
    CACHE_DRIVER          = "file"
    SESSION_DRIVER        = "file"
    SESSION_SECURE_COOKIE = "true"
    SESSION_COOKIE        = "user"
    SESSION_COOKIE_ADMIN  = "admin"
    MAIL_MAILER           = "log"
    RUN_MIGRATIONS        = "true"
  }

  app_secrets = {
    APP_KEY             = "base64:${random_id.app_key.b64_std}"
    DB_PASSWORD         = random_password.db.result
    ADMIN_SEED_PASSWORD = random_password.admin.result
  }
}

resource "aws_ssm_parameter" "env" {
  for_each = local.app_env
  name     = "${local.ssm_prefix}/${each.key}"
  type     = "String"
  value    = each.value
}

# MySQL root password: kept apart from the app's settings.
resource "aws_ssm_parameter" "mysql_root" {
  name  = "${local.ssm_mysql_prefix}/ROOT_PASSWORD"
  type  = "SecureString"
  value = random_password.db_root.result
}

resource "aws_ssm_parameter" "secret" {
  for_each = nonsensitive(toset(keys(local.app_secrets)))
  name     = "${local.ssm_prefix}/${each.key}"
  type     = "SecureString"
  value    = local.app_secrets[each.key]
}
