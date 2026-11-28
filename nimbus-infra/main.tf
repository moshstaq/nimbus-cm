data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "this" {
  name     = "${var.project_name}-rg"
  location = var.location
  tags     = var.tag
}
