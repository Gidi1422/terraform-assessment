# --- VARIABLES ---

variable "region" {
  description = "The AWS region to deploy the infrastructure in."
  type        = string
  default     = "us-east-1"
}

variable "key_pair_name" {
  description = "The name of the pre-existing SSH Key Pair in AWS."
  type        = string
}

variable "allowed_ssh_ip" {
  description = "The public IP address allowed to SSH to the Bastion host (must be in CIDR format, e.g., '1.2.3.4/32')."
  type        = string
}

variable "bastion_instance_type" {
  description = "The instance type for the Bastion Host."
  type        = string
  default     = "t3.micro"
}

variable "web_instance_type" {
  description = "The instance type for the Web Servers."
  type        = string
  default     = "t3.micro"
}

variable "db_instance_type" {
  description = "The instance type for the Database Server."
  type        = string
  default     = "t3.small"
}