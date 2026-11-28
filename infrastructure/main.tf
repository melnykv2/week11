provider "aws" {
  region = "eu-north-1"

  # Added to every resource this provider creates
  default_tags {
    tags = {
      Environment = var.environment
      Project     = "week11"
    }
  }
}
