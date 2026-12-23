terraform {

  backend "s3" {
    bucket       = "devops-tfstate-lkhs-25cc0133"
    key          = "devops-lab/terraform.tfstate"
    region       = "ap-northeast-1"
    use_lockfile = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "> 5.41.0"
    }
    tls = {
      source = "hashicorp/tls"
    }
    local = {
      source = "hashicorp/local"
    }
  }
}

provider "aws" {
  region = "ap-northeast-1"
}

# --- SSH 用の鍵（秘密鍵は、このフォルダに ansible-key.pem として保存される） ---
resource "tls_private_key" "ansible_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "ansible_key" {
  key_name   = "ansible-key"
  public_key = tls_private_key.ansible_key.public_key_openssh
}

resource "local_file" "ansible_pem" {
  content         = tls_private_key.ansible_key.private_key_pem
  filename        = "${path.module}/ansible-key.pem"
  file_permission = "0600"
}

# --- セキュリティグループ（80番と、SSH の22番を許可） ---
resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  description = "Allow HTTP and SSH in, all out"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- EC2（user_data は使わない。設定は Ansible で行う） ---
resource "aws_instance" "test_server" {
  ami                    = "ami-0341998d0c7bee731"
  instance_typee         = "t3.micro"
  key_name               = aws_key_pair.ansible_key.key_name
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  tags = {
    Name = "Testinstance"
  }
}

output "public_ip" {
  value = aws_instance.test_server.public_ip
}

output "wordpress_url" {
  value = "http://${aws_instance.test_server.public_ip}"
}
