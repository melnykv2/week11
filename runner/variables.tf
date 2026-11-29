variable "runner_token" {
  type        = string
  description = "Registration token from Settings → Actions → Runners → New self-hosted runner (valid 1 hour)"
  sensitive   = true
}

variable "github_repo" {
  type    = string
  default = "melnykv2/week11"
}

variable "runner_labels" {
  type    = string
  default = "week11"
}

variable "runner_version" {
  type    = string
  default = "2.338.2"
}

variable "instance_type" {
  type    = string
  default = "c7i-flex.large" # 4 GB: smallest free-tier-eligible type that runs the full pipeline
}
