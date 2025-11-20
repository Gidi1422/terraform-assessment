#!/bin/bash
# Script to install and set up PostgreSQL on Amazon Linux 2

# 1. Install PostgreSQL server
sudo amazon-linux-extras install postgresql14 -y
sudo yum install -y postgresql-server

# 2. Initialize the database
# Note: For production, this requires much more security, but this is for setup.
sudo postgresql-setup initdb

# 3. Start and enable the PostgreSQL service
sudo systemctl start postgresql
sudo systemctl enable postgresql

# 4. Configure PostgreSQL to allow remote connections (Crucial for Bastion access)
# This will listen on all interfaces (0.0.0.0/0), which is fine within the private subnet.
# In a true prod environment, this would be highly restricted to the Web SG.
echo "listen_addresses = '*'" | sudo tee -a /var/lib/pgsql/data/postgresql.conf

# 5. Modify pg_hba.conf to allow connections from the private subnet range (10.0.3.0/24 and 10.0.4.0/24)
# We assume the Web Servers are in the 10.0.0.0/16 range for simplicity.
# This allows connections from the entire VPC range.
echo "host    all             all             10.0.0.0/16               md5" | sudo tee -a /var/lib/pgsql/data/pg_hba.conf

# 6. Restart the service to apply changes
sudo systemctl restart postgresql

# 7. Set a password for the default postgres user (REQUIRED for SSH access later)
# NOTE: Replace 'password123' with a secure password and remember it for the SSH evidence step.
sudo su - postgres -c "psql -c \"ALTER USER postgres WITH PASSWORD 'password123';\""

# Set up a simple database for connectivity testing
sudo su - postgres -c "psql -c \"CREATE DATABASE techcorp_db;\""