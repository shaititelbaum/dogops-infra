resource "aws_secretsmanager_secret" "db_secret" {
  count                   = var.environment == "multi-tenant" ? 0 : 1
  name                    = "devops-dogops/${var.environment}/postgres"
  description             = "Database credentials for the ${var.environment} environment"
  recovery_window_in_days = 0

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Environment = var.environment
    Project     = "devops-dogops"
  }
}

resource "aws_secretsmanager_secret_version" "db_secret_val" {
  count     = var.environment == "multi-tenant" ? 0 : 1
  secret_id = aws_secretsmanager_secret.db_secret[0].id

  secret_string = jsonencode({
    username = var.postgres_username
    password = var.postgres_password
    host     = var.db_host
  })
}

data "aws_secretsmanager_secret" "slack" {
  name = "dogops/slack"
}

data "aws_secretsmanager_secret_version" "slack_val" {
  secret_id = data.aws_secretsmanager_secret.slack.id
}

resource "kubernetes_secret_v1" "slack_webhook" {
  metadata {
    name      = "slack-webhook-secret"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }
  data = {
    url = jsondecode(data.aws_secretsmanager_secret_version.slack_val.secret_string)["webhook_url"]
  }
}