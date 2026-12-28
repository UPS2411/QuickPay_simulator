locals {
  subdomain = try(jsondecode(data.http.workers_subdomain.response_body).result.subdomain, null)
}

output "api_url" {
  description = "Base URL for the frontend and admin panel"
  value = (local.subdomain == null
    ? "Could not read your workers.dev subdomain. Find the URL in Cloudflare dashboard > Workers & Pages > ${var.project_name}-api"
  : "https://${var.project_name}-api.${local.subdomain}.workers.dev")
}

output "database_name" {
  value = cloudflare_d1_database.db.name
}
