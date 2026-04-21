terraform {
  backend "azurerm" {
    resource_group_name  = "freshtrack-tfstate-rg"
    storage_account_name = "<your-state-sa-name>"     # from Challenge 1
    container_name       = "tfstate"
    key                  = "phase-1/dev/terraform.tfstate"
  }
}
