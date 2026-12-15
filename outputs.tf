output "namespace" {
  description = "Namespace where the application must be deployed."
  value       = kubernetes_namespace_v1.workshop.metadata[0].name
}

output "db_url" {
  description = "JDBC URL published in the workshop-db ConfigMap."
  value       = local.db_url
}

output "db_instance_identifier" {
  description = "RDS instance identifier, to check in the console that it was removed after destroy."
  value       = aws_db_instance.this.identifier
}

### Connection contract with workshop-auth-lambda (customer-cpf-authentication) ###
# No secret is published here: the Lambda receives only the name of the SSM parameter that holds the password.

output "db_address" {
  description = "RDS host name, reachable only inside the VPC."
  value       = aws_db_instance.this.address
}

output "db_port" {
  description = "RDS port."
  value       = aws_db_instance.this.port
}

output "database_name" {
  description = "Schema that holds customer_auth_view."
  value       = var.database_name
}

output "rds_security_group_id" {
  description = "Security group of the RDS; workshop-auth-lambda adds an ingress rule from its own security group."
  value       = aws_security_group.rds.id
}

output "db_reader_username" {
  description = "Read-only MySQL user created by the application (Flyway callback) with SELECT on customer_auth_view."
  value       = "customer_auth_reader"
}

output "db_reader_password_parameter" {
  description = "Name (not the value) of the SSM SecureString parameter with the read-only user's password."
  value       = aws_ssm_parameter.customer_auth_reader_password.name
}
