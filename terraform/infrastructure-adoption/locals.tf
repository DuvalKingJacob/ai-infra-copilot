locals {
  baseline_tags = {
    Demo      = "infrastructure-adoption"
    DemoId    = var.demo_id
    ManagedBy = "manual"
  }
  tags = var.compliant_tags ? merge(local.baseline_tags, {
    Environment = "demo"
    Owner       = var.owner
    ManagedBy   = "Terraform"
  }) : local.baseline_tags
}
