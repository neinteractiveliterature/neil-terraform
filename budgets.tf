# The budget watches spend before credits, so that it tracks real usage while AWS credits are paying for it. A normal
# month is around $75, so the 85% alert means that something changed.
#
# The database's reservation (modules/shared_infrastructure/neil_production_db.tf) runs out around May 20, 2027. Credits can't buy one up front, so
# the plan is a no-upfront reservation, once AWS confirms that credits can pay for it. That would add about $17 a month,
# and the limit will need raising to match.
import {
  to = aws_budgets_budget.monthly_cost
  id = "${data.aws_caller_identity.current.account_id}:My Monthly Cost Budget"
}

resource "aws_budgets_budget" "monthly_cost" {
  name              = "My Monthly Cost Budget"
  budget_type       = "COST"
  billing_view_arn  = "arn:aws:billing::${data.aws_caller_identity.current.account_id}:billingview/primary"
  limit_amount      = "90.0"
  limit_unit        = "USD"
  time_unit         = "MONTHLY"
  time_period_start = "2024-12-01_00:00"
  metrics           = ["UnblendedCost"]

  filter_expression {
    not {
      dimensions {
        key    = "RECORD_TYPE"
        values = ["Credit", "Refund"]
      }
    }
  }

  dynamic "notification" {
    for_each = [["ACTUAL", 85], ["ACTUAL", 100], ["FORECASTED", 100]]

    content {
      notification_type          = notification.value[0]
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value[1]
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = ["webmaster@interactiveliterature.org"]
    }
  }
}
