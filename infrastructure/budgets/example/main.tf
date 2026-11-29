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

  tags = {
    Environment = "management"
  }
}
