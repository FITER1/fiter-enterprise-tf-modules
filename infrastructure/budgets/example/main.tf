# Organization budget, one per-account budget and SERVICE anomaly detection, run in the management account.

provider "aws" {
  region = "us-east-1"
}

module "budgets" {
  source = "../"

  limit_amount = 5000

  subscriber_emails = ["finops@example.com"]
  sns_topic_arn     = "arn:aws:sns:us-east-1:111111111111:cost-alerts"

  account_budgets = {
    production = {
      account_id   = "222222222222"
      limit_amount = 3000
    }
  }

  anomaly_threshold_usd = 100

  # Accounts with an auto-created Default-Services-Monitor must reuse it (`aws ce get-anomaly-monitors`).
  # anomaly_monitor_arn = "arn:aws:ce::111111111111:anomalymonitor/00000000-0000-0000-0000-000000000000"

  tags = {
    Environment = "management"
  }
}
