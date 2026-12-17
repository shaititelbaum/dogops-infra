variable "environment" { type = string }
variable "vpc_id" { type = string }
variable "private_subnets" { type = list(string) }
variable "vpc_cidr" { type = string }

variable "postgres_username" {
  type    = string
  default = "ShaiAdmin"
}

variable "postgres_password" {
  type      = string
  sensitive = true
}
