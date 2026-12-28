variable "cloudflare_api_token" {
  description = "Cloudflare API token"
  type        = string
  sensitive   = true
}

variable "account_id" {
  description = "Cloudflare account ID"
  type        = string
}

# Everything below has a default. No editing needed.

variable "project_name" {
  description = "Prefix for the Worker and database names"
  type        = string
  default     = "quickpay"
}

variable "admin_password" {
  description = "Password for the admin API"
  type        = string
  sensitive   = true
  default     = "1234"
}

variable "initial_balance" {
  description = "Starting balance for new accounts (whole number)"
  type        = number
  default     = 1000
}

variable "allowed_origin" {
  description = "Website allowed to call the API from a browser (* = any)"
  type        = string
  default     = "*"
}
