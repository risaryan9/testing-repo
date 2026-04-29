variable "environment" {
  description = "Deployment environment name"
  type        = string
  default     = "production"
}

variable "region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project tag applied to all resources"
  type        = string
  default     = "acme"
}

variable "owner_team" {
  description = "Owning team for cost allocation"
  type        = string
  default     = "platform"
}

variable "vpc_cidr" {
  description = "CIDR block for the main VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type_web" {
  description = "Instance type for web tier"
  type        = string
  default     = "t3.medium"
}

variable "rds_engine_version" {
  description = "MySQL engine version"
  type        = string
  default     = "5.7"
}
