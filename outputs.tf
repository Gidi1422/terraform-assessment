# --- OUTPUTS ---

output "vpc_id" {
  description = "The ID of the provisioned VPC"
  value       = aws_vpc.techcorp_vpc.id
}

output "load_balancer_dns_name" {
  description = "The DNS name of the Application Load Balancer (This is the URL of your Web Application)"
  value       = aws_lb.techcorp_alb.dns_name
}

output "bastion_public_ip" {
  description = "The Public IP address of the Bastion Host (Use this to SSH first)"
  value       = aws_instance.bastion.public_ip
}