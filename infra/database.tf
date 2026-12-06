# MySQL runs in a Docker container on the EC2 server (instead of RDS) to keep
# the monthly cost low. To keep the data safe:
#   1. MySQL's data lives on its OWN EBS disk, separate from the server.
#      If the server is replaced, the new one re-attaches the same disk.
#   2. A daily backup (mysqldump) is uploaded to a private S3 bucket.

resource "random_password" "db" {
  length  = 24
  special = false
}

resource "random_password" "db_root" {
  length  = 24
  special = false
}

# --- Separate data disk --------------------------------------------------------
resource "aws_ebs_volume" "mysql_data" {
  availability_zone = aws_subnet.public[0].availability_zone
  size              = var.mysql_volume_size_gb
  type              = "gp3"
  encrypted         = true
  tags              = { Name = "${var.project_name}-mysql-data" }
}

resource "aws_volume_attachment" "mysql_data" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.mysql_data.id
  instance_id = aws_instance.web.id
  # Stop the server before detaching so MySQL shuts down cleanly first.
  stop_instance_before_detaching = true
}

# --- Daily backups -------------------------------------------------------------
resource "aws_s3_bucket" "backups" {
  bucket        = "${var.project_name}-backups-${random_id.suffix.hex}"
  force_destroy = true # portfolio setting: lets `terraform destroy` remove it
}

resource "aws_s3_bucket_public_access_block" "backups" {
  bucket                  = aws_s3_bucket.backups.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id

  rule {
    id     = "expire-old-backups"
    status = "Enabled"
    filter {}
    expiration {
      days = var.backup_retention_days
    }
  }
}
