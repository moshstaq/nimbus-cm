variable "project_name" {
  description = "base name for all resource"
  type        = string
  default     = "nimbus"
}


variable "location" {
  description = "location for all resource"
  type        = string
  default     = "East US2"
}


variable "tag" {
  description = "resource identifier"
  type        = map(string)
  default = {
    environment = "dev"
    owner       = "nimbus-cm"
  }
}


variable "acr_sku" {
  description = "Azure container register SKU"
  type        = string
  default     = "Basic"
}


variable "aks_node_count" {
  description = "number of nodes in the default AKS node pool"
  type        = number
  default     = 1
}


variable "aks_vm_size" {
  description = "VM sizes for AKS nodes"
  type        = string
  default     = "Standard_B2s"
}

variable "kv_sku" {
  description = "key vault sku"
  type        = string
  default     = "standard"
}


variable "storage_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"
}

