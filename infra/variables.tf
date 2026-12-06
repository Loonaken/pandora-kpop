variable "aws_region" {
  description = "AWS region. ap-northeast-1 is Tokyo."
  type        = string
  default     = "ap-northeast-1"
}

variable "project_name" {
  description = "Short name used for resource names, tags and the SSM parameter path."
  type        = string
  default     = "pandora-kpop"
}

variable "github_repository" {
  description = "GitHub repository (owner/name) that is allowed to deploy."
  type        = string
  default     = "Loonaken/pandora-kpop"
}

variable "github_branch" {
  description = "Only workflows on this branch may assume the deploy role."
  type        = string
  default     = "main"
}

variable "create_github_oidc_provider" {
  description = "Set to false if the AWS account already has the token.actions.githubusercontent.com OIDC provider."
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "EC2 size. t3.micro (1 GB) runs Laravel + MySQL with a swap file; use t3.small for more headroom."
  type        = string
  default     = "t3.micro"
}

variable "mysql_volume_size_gb" {
  description = "Size of the separate EBS disk that holds the MySQL data."
  type        = number
  default     = 8
}

variable "backup_retention_days" {
  description = "How many days of daily MySQL backups to keep in S3."
  type        = number
  default     = 14
}

variable "budget_alert_email" {
  description = "Email for a monthly cost alert. Leave empty to skip the budget."
  type        = string
  default     = ""
}

variable "stop_server_at_budget" {
  description = "Automatically stop the EC2 server when the month's cost reaches 100% of the budget."
  type        = bool
  default     = true
}

variable "monthly_budget_usd" {
  description = "Monthly budget (USD): email at 80%, server auto-stop at 100%."
  type        = string
  default     = "25"
}
