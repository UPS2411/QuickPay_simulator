terraform {
  required_version = ">= 1.5"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.30"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.4"
    }
  }
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

# Signs login, admin and payment-request tokens
resource "random_password" "token_secret" {
  length  = 48
  special = false
}

resource "cloudflare_d1_database" "db" {
  account_id = var.account_id
  name       = "${var.project_name}-db"

  read_replication = {
    mode = "disabled"
  }
}

# The API. It creates the database tables itself on the first request.
resource "cloudflare_workers_script" "api" {
  account_id         = var.account_id
  script_name        = "${var.project_name}-api"
  content_file       = "${path.module}/worker.js"
  content_sha256     = filesha256("${path.module}/worker.js")
  main_module        = "worker.js"
  compatibility_date = "2026-08-01"

  bindings = [
    {
      name        = "DB"
      type        = "d1"
      database_id = cloudflare_d1_database.db.id
    },
    {
      name = "TOKEN_SECRET"
      type = "secret_text"
      text = random_password.token_secret.result
    },
    {
      name = "ADMIN_PASSWORD"
      type = "secret_text"
      text = var.admin_password
    },
    {
      name = "INITIAL_BALANCE"
      type = "plain_text"
      text = tostring(var.initial_balance)
    },
    {
      name = "ALLOWED_ORIGIN"
      type = "plain_text"
      text = var.allowed_origin
    },
  ]

  observability = {
    enabled = true
  }
}

# Publishes the API on https://<name>.<your-subdomain>.workers.dev
resource "cloudflare_workers_script_subdomain" "api" {
  account_id  = var.account_id
  script_name = cloudflare_workers_script.api.script_name
  enabled     = true
}

# Looks up your workers.dev subdomain so the full API URL can be printed
data "http" "workers_subdomain" {
  url = "https://api.cloudflare.com/client/v4/accounts/${var.account_id}/workers/subdomain"

  request_headers = {
    Authorization = "Bearer ${var.cloudflare_api_token}"
  }

  depends_on = [cloudflare_workers_script_subdomain.api]
}
