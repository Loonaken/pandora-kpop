# Cost safety net (only created when budget_alert_email is set).
#
# AWS has no hard spending cap, so this does the next best thing:
#   - at 80% of the monthly budget: email warning
#   - at 100%: AWS automatically STOPS the EC2 server and emails you
# The site is offline until you start the server again (EC2 console -> Start).
# Disks and the public IP still cost a little while stopped (~$6/month).
# Billing data can lag by several hours, so the bill may slightly overshoot.

locals {
  budget_enabled = var.budget_alert_email != ""
}

resource "aws_budgets_budget" "monthly" {
  count        = local.budget_enabled ? 1 : 0
  name         = "${var.project_name}-monthly"
  budget_type  = "COST"
  limit_amount = var.monthly_budget_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }
}

# Role that AWS Budgets uses to stop the server.
data "aws_iam_policy_document" "budgets_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "budget_action" {
  count              = local.budget_enabled && var.stop_server_at_budget ? 1 : 0
  name               = "${var.project_name}-budget-action"
  assume_role_policy = data.aws_iam_policy_document.budgets_trust.json
}

resource "aws_iam_role_policy_attachment" "budget_action" {
  count      = local.budget_enabled && var.stop_server_at_budget ? 1 : 0
  role       = aws_iam_role.budget_action[0].name
  policy_arn = "arn:aws:iam::aws:policy/AWSBudgetsActions_RolePolicyForResourceAdministrationWithSSM"
}

resource "aws_budgets_budget_action" "stop_server" {
  count              = local.budget_enabled && var.stop_server_at_budget ? 1 : 0
  budget_name        = aws_budgets_budget.monthly[0].name
  action_type        = "RUN_SSM_DOCUMENTS"
  approval_model     = "AUTOMATIC"
  notification_type  = "ACTUAL"
  execution_role_arn = aws_iam_role.budget_action[0].arn

  action_threshold {
    action_threshold_type  = "PERCENTAGE"
    action_threshold_value = 100
  }

  definition {
    ssm_action_definition {
      action_sub_type = "STOP_EC2_INSTANCES"
      region          = var.aws_region
      instance_ids    = [aws_instance.web.id]
    }
  }

  subscriber {
    address           = var.budget_alert_email
    subscription_type = "EMAIL"
  }

  depends_on = [aws_iam_role_policy_attachment.budget_action]
}
