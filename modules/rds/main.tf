# ==============================================================================
# 🗄️ DATABASE SECURITY & COST CONTROL
# ==============================================================================
# 1. Cost: allocated_storage is fixed at 20GB. No autoscaling means no surprise bills.
# 2. Security: publicly_accessible is FALSE, and the Security Group strictly
#    allows traffic ONLY from the EKS VPC CIDR. It is walled off from the internet.
# ==============================================================================

# 1. חומת האש (Security Group) - מאפשרת גישה רק מתוך הקלאסטר שלך
resource "aws_security_group" "rds" {
  name        = "devops-dogops-rds-sg-${var.environment}"
  description = "Allow PostgreSQL traffic from EKS"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }
}

# 2. קבוצת הרשת - ממקמת את ה-DB ב-Private Subnets (ללא גישה מהאינטרנט)
resource "aws_db_subnet_group" "rds" {
  name       = "devops-dogops-rds-subnet-group-${var.environment}"
  subnet_ids = var.private_subnets
}

# 3. השרת עצמו
resource "aws_db_instance" "postgres" {
  identifier        = "devops-dogops-db-${var.environment}"
  engine            = "postgres"
  engine_version    = "16"
  instance_class    = "db.t3.micro" # השרת הזול והמשתלם ביותר
  allocated_storage = 20

  db_name  = "dogopsdb" # הדאטהבייס הראשוני שניצור
  username = var.postgres_username
  password = var.postgres_password

  db_subnet_group_name   = aws_db_subnet_group.rds.name
  vpc_security_group_ids = [aws_security_group.rds.id]

  skip_final_snapshot = true # חובה בפרויקטים כדי שהשרת יימחק מהר כשנרצה
  publicly_accessible = false
}