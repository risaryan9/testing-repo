terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# ============================================================
# NETWORKING — VPC, Subnets, Security Groups
# ============================================================

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true  # VULN: every EC2 in this subnet gets a public IP automatically

  tags = {
    Name = "public-subnet"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

# VULN: Security group allows ALL inbound traffic from 0.0.0.0/0 on every port
resource "aws_security_group" "wide_open" {
  name        = "wide-open-sg"
  description = "Allows all inbound and outbound traffic"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # VULN: open to entire internet
  }

  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]  # VULN: UDP also wide open
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "wide-open-sg"
  }
}

# VULN: SSH open to the entire internet
resource "aws_security_group" "ssh_open" {
  name        = "ssh-open-sg"
  description = "SSH access from anywhere"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # VULN: SSH exposed to public internet
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ============================================================
# S3 BUCKETS
# ============================================================

# VULN: Public S3 bucket — ACL set to public-read, no block public access
resource "aws_s3_bucket" "public_data" {
  bucket = "acme-public-data-store"

  tags = {
    Name        = "public-data"
    Environment = "production"
  }
}

resource "aws_s3_bucket_acl" "public_data_acl" {
  bucket = aws_s3_bucket.public_data.id
  acl    = "public-read"  # VULN: anyone on the internet can read this bucket
}

# VULN: No public access block — all four settings left at false/default
resource "aws_s3_bucket_public_access_block" "public_data_block" {
  bucket = aws_s3_bucket.public_data.id

  block_public_acls       = false  # VULN
  block_public_policy     = false  # VULN
  ignore_public_acls      = false  # VULN
  restrict_public_buckets = false  # VULN
}

# VULN: No encryption on S3 bucket
resource "aws_s3_bucket" "logs" {
  bucket = "acme-application-logs"
  # VULN: no server_side_encryption_configuration block
  # VULN: no versioning enabled
  # VULN: no lifecycle rules — logs accumulate forever

  tags = {
    Name        = "app-logs"
    Environment = "production"
  }
}

# VULN: Bucket policy allows any AWS principal to read (effectively public)
resource "aws_s3_bucket_policy" "logs_policy" {
  bucket = aws_s3_bucket.logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowAnyAWSPrincipal"
        Effect    = "Allow"
        Principal = "*"           # VULN: wildcard principal
        Action    = "s3:GetObject"
        Resource  = "arn:aws:s3:::acme-application-logs/*"
      }
    ]
  })
}

# VULN: Secrets bucket — public read, no encryption, no versioning
resource "aws_s3_bucket" "secrets_backup" {
  bucket = "acme-secrets-backup-prod"
  # VULN: bucket name reveals sensitive purpose
  # VULN: no encryption
}

resource "aws_s3_bucket_acl" "secrets_backup_acl" {
  bucket = aws_s3_bucket.secrets_backup.id
  acl    = "public-read"  # VULN: secrets bucket is publicly readable
}

# ============================================================
# IAM — Roles, Policies, Users
# ============================================================

# VULN: IAM policy with wildcard action and wildcard resource — full admin access
resource "aws_iam_policy" "overly_permissive" {
  name        = "OverlyPermissivePolicy"
  description = "Grants full access to everything"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "*"        # VULN: every AWS action allowed
        Resource = "*"        # VULN: every AWS resource
      }
    ]
  })
}

# VULN: IAM role with overly permissive trust policy — any EC2 instance can assume it
resource "aws_iam_role" "ec2_role" {
  name = "ec2-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ec2_admin" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"  # VULN: full admin attached to EC2 role
}

# VULN: Hardcoded access key and secret in IAM user — never do this
resource "aws_iam_user" "deploy_bot" {
  name = "deploy-bot"
  path = "/"
}

resource "aws_iam_access_key" "deploy_bot_key" {
  user = aws_iam_user.deploy_bot.name
  # VULN: access key created and likely stored in tfstate in plaintext
}

# VULN: IAM user with inline policy granting S3 full access
resource "aws_iam_user_policy" "deploy_bot_s3" {
  name = "deploy-bot-s3-full"
  user = aws_iam_user.deploy_bot.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:*"    # VULN: full S3 access
        Resource = "*"
      }
    ]
  })
}

# VULN: No MFA required on IAM user
# VULN: No password policy enforced
resource "aws_iam_account_password_policy" "weak" {
  minimum_password_length        = 6       # VULN: too short
  require_uppercase_characters   = false   # VULN
  require_lowercase_characters   = false   # VULN
  require_numbers                = false   # VULN
  require_symbols                = false   # VULN
  allow_users_to_change_password = true
  max_password_age               = 0       # VULN: passwords never expire
  password_reuse_prevention      = 0       # VULN: no reuse prevention
}

# ============================================================
# EC2 INSTANCES
# ============================================================

# VULN: EC2 in public subnet, SSH open, user_data contains hardcoded credentials
resource "aws_instance" "web_server" {
  ami                         = "ami-0c55b159cbfafe1f0"
  instance_type               = "t3.medium"
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.wide_open.id, aws_security_group.ssh_open.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_profile.name
  associate_public_ip_address = true  # VULN: public IP directly on instance

  # VULN: hardcoded credentials in user_data — visible in AWS console and metadata service
  user_data = <<-EOF
    #!/bin/bash
    export DB_PASSWORD="SuperSecret123!"
    export AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE"
    export AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
    export API_KEY="sk-prod-1234567890abcdef"
    apt-get update
    apt-get install -y nginx
    systemctl start nginx
  EOF

  # VULN: no IMDSv2 enforcement — metadata service v1 is exploitable via SSRF
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "optional"   # VULN: should be "required" to enforce IMDSv2
    http_put_response_hop_limit = 2             # VULN: hop limit > 1 allows container escapes to steal creds
  }

  # VULN: root volume not encrypted
  root_block_device {
    volume_size = 30
    encrypted   = false  # VULN
  }

  # VULN: EBS volume monitoring disabled, no termination protection
  disable_api_termination = false

  tags = {
    Name = "web-server"
  }
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "ec2-instance-profile"
  role = aws_iam_role.ec2_role.name
}

# VULN: second EC2 instance — bastion host with no key pair restriction
resource "aws_instance" "bastion" {
  ami                         = "ami-0c55b159cbfafe1f0"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.ssh_open.id]
  associate_public_ip_address = true

  # VULN: no key_name specified — relies on password auth or is accessible without key
  # VULN: no monitoring enabled

  tags = {
    Name = "bastion-host"
  }
}

# ============================================================
# RDS DATABASE
# ============================================================

# VULN: RDS instance publicly accessible, no encryption, no deletion protection
resource "aws_db_instance" "main_db" {
  identifier              = "prod-main-db"
  engine                  = "mysql"
  engine_version          = "5.7"   # VULN: EOL MySQL version
  instance_class          = "db.t3.medium"
  allocated_storage       = 100
  db_name                 = "appdb"
  username                = "admin"
  password                = "password123"   # VULN: hardcoded weak password in plaintext
  publicly_accessible     = true            # VULN: database exposed to public internet
  skip_final_snapshot     = true            # VULN: no final snapshot on deletion
  deletion_protection     = false           # VULN: can be deleted without protection
  backup_retention_period = 0               # VULN: automated backups disabled
  storage_encrypted       = false           # VULN: data at rest not encrypted
  multi_az                = false           # VULN: no high availability

  vpc_security_group_ids = [aws_security_group.wide_open.id]  # VULN: wide-open SG on database

  # VULN: no parameter group enforcing SSL connections
  # VULN: no enhanced monitoring
  # VULN: no performance insights

  tags = {
    Name        = "prod-main-db"
    Environment = "production"
  }
}

# ============================================================
# SECRETS MANAGER (ironic — improperly configured)
# ============================================================

# VULN: Secret stored without encryption key, no rotation configured
resource "aws_secretsmanager_secret" "db_password" {
  name        = "prod/db/password"
  description = "Production database password"
  # VULN: no kms_key_id — uses default AWS key, no customer-managed key
  # VULN: no rotation_rules block — secret never rotates
}

resource "aws_secretsmanager_secret_version" "db_password_value" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = "password123"  # VULN: same hardcoded weak password as the DB
}

# ============================================================
# CLOUDTRAIL — LOGGING
# ============================================================

# VULN: CloudTrail disabled / not created at all for most regions
# VULN: The one trail that exists has log file validation off and is not multi-region
resource "aws_cloudtrail" "main" {
  name                          = "main-trail"
  s3_bucket_name                = aws_s3_bucket.logs.id
  include_global_service_events = false  # VULN: IAM events not captured
  is_multi_region_trail         = false  # VULN: only covers us-east-1
  enable_log_file_validation    = false  # VULN: logs can be tampered with undetected

  # VULN: no cloud_watch_logs_group_arn — no alerting on suspicious activity
  # VULN: no event_selector for data events (S3 GetObject, etc.)
}

# ============================================================
# KMS — KEY MANAGEMENT
# ============================================================

# VULN: KMS key has no rotation enabled and overly permissive key policy
resource "aws_kms_key" "main" {
  description             = "Main encryption key"
  deletion_window_in_days = 7       # VULN: very short window
  enable_key_rotation     = false   # VULN: key never rotates

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowAll"
        Effect    = "Allow"
        Principal = { AWS = "*" }  # VULN: any AWS principal can use this key
        Action    = "kms:*"
        Resource  = "*"
      }
    ]
  })
}

# ============================================================
# LAMBDA
# ============================================================

# VULN: Lambda with admin role, no VPC, env vars contain secrets in plaintext
resource "aws_lambda_function" "processor" {
  function_name = "data-processor"
  role          = aws_iam_role.ec2_role.arn  # VULN: reusing EC2 admin role for Lambda
  handler       = "index.handler"
  runtime       = "nodejs14.x"               # VULN: EOL Node.js runtime
  filename      = "function.zip"

  # VULN: secrets in environment variables — visible in AWS console in plaintext
  environment {
    variables = {
      DB_HOST     = aws_db_instance.main_db.address
      DB_PASSWORD = "password123"                             # VULN
      API_SECRET  = "hardcoded-api-secret-do-not-share"       # VULN
      JWT_SECRET  = "jwt-super-secret-1234"                   # VULN
    }
  }

  # VULN: no VPC config — Lambda has unrestricted internet access
  # VULN: no reserved_concurrent_executions — susceptible to DoS via runaway invocations
  # VULN: no dead_letter_config — failures silently dropped
  # VULN: no tracing_config (X-Ray disabled)

  tags = {
    Name = "data-processor"
  }
}

# VULN: Lambda function URL with no auth — publicly invokable by anyone
resource "aws_lambda_function_url" "processor_url" {
  function_name      = aws_lambda_function.processor.function_name
  authorization_type = "NONE"  # VULN: no authentication required to invoke Lambda
}

# ============================================================
# EKS CLUSTER
# ============================================================

# VULN: EKS cluster with public endpoint and no envelope encryption
resource "aws_eks_cluster" "main" {
  name     = "prod-cluster"
  role_arn = aws_iam_role.ec2_role.arn  # VULN: reusing EC2 admin role

  vpc_config {
    subnet_ids              = [aws_subnet.public.id]
    endpoint_public_access  = true   # VULN: Kubernetes API server exposed to internet
    endpoint_private_access = false  # VULN: no private access
    public_access_cidrs     = ["0.0.0.0/0"]  # VULN: any IP can reach the API server
  }

  # VULN: no encryption_config block — etcd not encrypted at rest
  # VULN: no enabled_cluster_log_types — no control plane logging

  tags = {
    Name = "prod-cluster"
  }
}

# ============================================================
# ELASTICACHE (Redis)
# ============================================================

# VULN: Redis with no auth token, no encryption in transit or at rest
resource "aws_elasticache_cluster" "session_cache" {
  cluster_id           = "session-cache"
  engine               = "redis"
  node_type            = "cache.t3.micro"
  num_cache_nodes      = 1
  parameter_group_name = "default.redis7"
  port                 = 6379

  # VULN: no auth_token — Redis accessible without password
  # VULN: no transit_encryption_enabled
  # VULN: no at_rest_encryption_enabled
  # VULN: attached to wide-open security group (implicit via subnet group default)

  tags = {
    Name = "session-cache"
  }
}

# ============================================================
# OUTPUT — leaks sensitive values into Terraform state + stdout
# ============================================================

# VULN: sensitive outputs printed in plaintext
output "db_password" {
  value     = aws_db_instance.main_db.password
  sensitive = false  # VULN: should be true — password printed to terminal on apply
}

output "deploy_bot_secret" {
  value     = aws_iam_access_key.deploy_bot_key.secret
  sensitive = false  # VULN: IAM secret key printed in plaintext
}

output "lambda_url" {
  value = aws_lambda_function_url.processor_url.function_url
  # VULN: publicly accessible URL exposed in output
}
