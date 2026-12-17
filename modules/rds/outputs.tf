output "db_address" {
  description = "The address of the RDS instance"
  value       = aws_db_instance.postgres.address
}
