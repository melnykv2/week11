terraform {
  backend "s3" {
    region       = "eu-north-1"
    use_lockfile = true
    encrypt      = true
  }
}
