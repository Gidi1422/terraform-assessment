#!/bin/bash
# Script to install Apache web server on Amazon Linux 2

# 1. Update the system and install Apache
sudo yum update -y
sudo yum install -y httpd

# 2. Start and enable the Apache service
sudo systemctl start httpd
sudo systemctl enable httpd

# 3. Get the Instance ID and use it in the HTML file
INSTANCE_ID=$(curl -s http://169.254.169.254/latest/meta-data/instance-id)

# 4. Create a simple index.html page
sudo echo "
<!DOCTYPE html>
<html>
<head>
    <title>TechCorp Web Server</title>
</head>
<body style='font-family: Arial; text-align: center; background-color: #f4f4f9; padding: 50px;'>
    <h1 style='color: #007bff;'>SUCCESS! TechCorp Web Application is Running.</h1>
    <p style='font-size: 1.2em;'>This page is being served from Instance ID:</p>
    <h2 style='color: #28a745;'>$INSTANCE_ID</h2>
</body>
</html>
" | sudo tee /var/www/html/index.html

# NOTE: For advanced assignments, you would typically configure a separate user 
# and service for application deployment, but this meets the basic requirement.