variable "vpc_id" {
  description = "VPC ID to attach private subnet to"
  type        = string
}

variable "private_cidr" {
  description = "CIDR block for the private subnet"
  type        = string
  default     = "10.0.2.0/24"
}

resource "aws_subnet" "private" {
  vpc_id     = var.vpc_id
  cidr_block = var.private_cidr

  tags = {
    Name = "private-subnet"
  }
}

output "private_subnet_id" {
  value = aws_subnet.private.id
}
