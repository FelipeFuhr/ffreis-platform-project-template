## DIFF: New File - budgets.tf
# Purpose: AWS Budgets + SNS alerts for cost governance

# Budget notification SNS topic
resource "aws_sns_topic" "budget_alerts" {
  count             = var.enable_budgets ? 1 : 0
  name              = "${var.project_name}-${var.environment}-budget-alerts"
  kms_master_key_id = aws_kms_key.sns[0].arn

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-budget-alerts"
    }
  )
}

data "aws_iam_policy_document" "budget_alerts_sns" {
  count = var.enable_budgets ? 1 : 0
  statement {
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.budget_alerts[0].arn]

    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }
  }
}

resource "aws_sns_topic_policy" "budget_alerts" {
  count  = var.enable_budgets ? 1 : 0
  arn    = aws_sns_topic.budget_alerts[0].arn
  policy = data.aws_iam_policy_document.budget_alerts_sns[0].json
}

# Email subscriptions
resource "aws_sns_topic_subscription" "budget_alerts_email" {
  for_each = var.enable_budgets ? var.budget_alert_emails : toset([])

  topic_arn = aws_sns_topic.budget_alerts[0].arn
  protocol  = "email"
  endpoint  = each.value
}

# Monthly spend budget with alerts at multiple thresholds
resource "aws_budgets_budget" "monthly" {
  count = var.enable_budgets && var.monthly_budget_limit > 0 ? 1 : 0

  name              = "${var.project_name}-${var.environment}-monthly"
  budget_type       = "COST"
  time_unit         = "MONTHLY"
  limit_unit        = "USD"
  limit_amount      = tostring(var.monthly_budget_limit)
  time_period_start = "2024-01-01_00:00"
  time_period_end   = "2087-12-31_23:59"

  # One notification per threshold. These belong on the budget itself, not in a
  # separate resource: aws_budgets_budget_action is for budgets that *act* when a
  # threshold trips (apply an IAM policy, stop an instance), and it requires an
  # execution role carrying the policy to apply. This template only wants to be
  # told about spend, so a notification is both the correct resource and the one
  # that does not need a privileged role.
  dynamic "notification" {
    for_each = var.budget_alert_thresholds
    content {
      comparison_operator       = "GREATER_THAN"
      notification_type         = "FORECASTED"
      threshold                 = notification.value
      threshold_type            = "PERCENTAGE"
      subscriber_sns_topic_arns = [aws_sns_topic.budget_alerts[0].arn]
    }
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${var.project_name}-monthly-budget"
    }
  )

  depends_on = [aws_sns_topic_policy.budget_alerts]
}

# Data source for current AWS account
data "aws_caller_identity" "current" {}
