# Hosts admin.html as its own Worker: https://<name>-admin.<your-subdomain>.workers.dev
resource "cloudflare_workers_script" "admin" {
  account_id         = var.account_id
  script_name        = "${var.project_name}-admin"
  main_module        = "admin.js"
  compatibility_date = "2026-08-01"

  content = <<-JS
    const PAGE = ${jsonencode(file("${path.module}/admin.html"))};
    export default {
      fetch() {
        return new Response(PAGE, {
          headers: {
            "Content-Type": "text/html; charset=utf-8",
            "Cache-Control": "no-store",
            "X-Frame-Options": "DENY",
          },
        });
      },
    };
  JS
}

resource "cloudflare_workers_script_subdomain" "admin" {
  account_id  = var.account_id
  script_name = cloudflare_workers_script.admin.script_name
  enabled     = true
}

output "admin_url" {
  value = (local.subdomain == null
    ? "Find the URL in Cloudflare dashboard > Workers & Pages > ${var.project_name}-admin"
  : "https://${var.project_name}-admin.${local.subdomain}.workers.dev")
}
