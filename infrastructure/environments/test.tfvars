environment = "test"
vpc_cidr    = "10.10.0.0/16"

network_http = {
  subnet_name = "subnet_http"
  cidr        = "10.10.1.0/24"
}

network_db = {
  subnet_name = "subnet_db"
  cidr        = "10.10.2.0/24"
}

http_instance_names = ["instance-http-1"]
db_instance_names   = ["instance-db-1"]
