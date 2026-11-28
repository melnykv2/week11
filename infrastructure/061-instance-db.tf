#### INSTANCE DB ####

# Create instance
resource "aws_instance" "db" {
  for_each      = var.db_instance_names
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  key_name      = aws_key_pair.user_key.key_name
  vpc_security_group_ids = [
    aws_security_group.administration.id,
    aws_security_group.db.id,
  ]
  metadata_options {
    http_tokens = "required"
  }
  root_block_device {
    encrypted = true
  }
  subnet_id = aws_subnet.db.id
  user_data = file("scripts/first-boot-db.sh")
  tags = {
    Name = "${each.key}-${var.environment}"
  }
  # user_data runs only on first boot, so the NAT route must exist before the instance starts
  depends_on = [aws_route_table_association.db]
}
