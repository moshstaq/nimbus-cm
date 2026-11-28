resource "azurerm_container_registry" "acr" {
  name                = "${var.project_name}acr21"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = var.acr_sku
  admin_enabled       = false

}
