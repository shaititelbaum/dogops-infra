variable "environment" { type = string }
variable "vpc_id" { type = string }
variable "private_subnets" { type = list(string) }
variable "node_instance_type" {
  type    = string
  default = "t3.medium"
}
