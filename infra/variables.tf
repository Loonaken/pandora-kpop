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
  description = "EC2 size for the web server."
  type        = string
  default     = "t3.micro"
}

variable "db_instance_class" {
  description = "RDS size for MySQL."
  type        = string
  default     = "db.t4g.micro"
}

variable "budget_alert_email" {
  description = "Email for a monthly cost alert. Leave empty to skip the budget."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly cost (USD) that triggers the alert email (at 80%)."
  type        = string
  default     = "40"
}
