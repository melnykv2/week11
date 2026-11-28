# parms file for aws ec2 cloud

#### ENVIRONMENT
variable "environment" {
  type        = string
  description = "Environment name, e.g. test or production"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,20}$", var.environment))
    error_message = "environment must be lowercase letters, digits or hyphens (2-21 characters)."
  }
}

#### VPC Network
variable "vpc_cidr" {
  type = string
}

variable "admin_cidr" {
  type        = string
  description = "CIDR allowed to connect over SSH"
  default     = "91.223.227.46/32"
}

#### HTTP PARAMS
variable "network_http" {
  type = map(string)
}

# Set number of instance
variable "http_instance_names" {
  type = set(string)
}

#### DB PARAMS
variable "network_db" {
  type = map(string)
}

# Set number of instance
variable "db_instance_names" {
  type = set(string)
}

# Set number of instance
variable "public_key" {
  type        = string
  description = "SSH public key to login into EC2 instance"
  default     = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQD3F6tyPEFEzV0LX3X8BsXdMsQz1x2cEikKDEY0aIj41qgxMCP/iteneqXSIFZBp5vizPvaoIR3Um9xK7PGoW8giupGn+EPuxIA4cDM4vzOqOkiMPhz5XK0whEjkVzTo4+S0puvDZuwIsdiW9mxhJc7tgBNL0cYlWSYVkz4G/fslNfRPW5mYAM49f4fhtxPb5ok4Q2Lg9dPKVHO/Bgeu5woMc7RY0p1ej6D4CKFE6lymSDJpW0YHX/wqE9+cfEauh7xZcG0q9t2ta6F6fmX0agvpFyZo8aFbXeUBr7osSCJNgvavWbM/06niWrOvYX2xwWdhXmXSrbX8ZbabVohBK41 email@example.com"
}
