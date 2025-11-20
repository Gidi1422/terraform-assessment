# Rename this file to 'terraform.tfvars' and update the values below.
#
# IMPORTANT: Before running terraform apply, you MUST:
# 1. Create an SSH Key Pair in the AWS console and use its name for 'key_pair_name'.
# 2. Find your current public IP address and put it in CIDR format (e.g., 192.168.1.1/32) for 'allowed_ssh_ip'.
# 3. Verify the AMI ID for your chosen region.

region              = "us-east-1"
key_pair_name       = "assessment-key" 
allowed_ssh_ip      = "105.113.95.146/32" 
web_instance_type   = "t3.micro"
db_instance_type    = "t3.small"
bastion_instance_type = "t3.micro"