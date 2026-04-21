variable "project"      { type = string; default = "freshtrack" }
variable "environment"  { type = string; default = "dev" }
variable "location"     { type = string; default = "eastus" }
variable "node_count"   { type = number; default = 2 }
variable "node_vm_size" { type = string; default = "Standard_D2s_v3" }
