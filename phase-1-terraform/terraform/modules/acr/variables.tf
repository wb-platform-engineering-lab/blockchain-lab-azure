variable "project"                 { type = string }
variable "environment"             { type = string }
variable "resource_group_name"     { type = string }
variable "location"                { type = string }
variable "sku"                     { type = string; default = "Basic" }
variable "aks_kubelet_identity_id" { type = string }
variable "tags"                    { type = map(string); default = {} }
