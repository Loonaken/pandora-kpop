output "site_url" {
  description = "Your live site (works after the first GitHub Actions deploy)."
  value       = local.site_url
}

output "github_variables" {
  description = "Add these under GitHub repo Settings > Secrets and variables > Actions > Variables."
  value = {
    AWS_ROLE_ARN    = aws_iam_role.github_deploy.arn
    AWS_REGION      = var.aws_region
    ECR_REPOSITORY  = aws_ecr_repository.app.name
    S3_MEDIA_BUCKET = aws_s3_bucket.media.bucket
    EC2_INSTANCE_ID = aws_instance.web.id
  }
}

output "admin_login" {
  description = "Admin account created by the seeders (run `terraform output -raw admin_password`)."
  value       = "test@test.com"
}

output "admin_password" {
  value     = random_password.admin.result
  sensitive = true
}
