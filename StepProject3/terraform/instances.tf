data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_instance" "master" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.subnet_public.id
  vpc_security_group_ids      = [aws_security_group.public_sg.id]
  associate_public_ip_address = true

  user_data = templatefile(
    "${path.module}/cloud-init/cloud-config.yaml",
    {
      ssh_public_key = file(var.public_key_path)
    }
  )
  user_data_replace_on_change = true

  tags = {
    Name  = "jenkins-master"
    Owner = "tophado1997@gmail.com"
  }
}

resource "aws_instance" "worker" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.small"
  subnet_id                   = aws_subnet.subnet_private.id
  vpc_security_group_ids      = [aws_security_group.private_sg.id]
  associate_public_ip_address = false

  instance_market_options {
    market_type = "spot"

    spot_options {
      spot_instance_type             = "one-time"
      instance_interruption_behavior = "terminate"
    }
  }

  user_data = templatefile(
    "${path.module}/cloud-init/cloud-config.yaml",
    {
      ssh_public_key = file(var.public_key_path)
    }
  )
  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 20
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name  = "jenkins-worker"
    Owner = "tophado1997@gmail.com"
  }
}

resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory.ini"

  content = templatefile(
    "${path.module}/templates/inventory.tftpl",
    {
      master_public_ip  = aws_instance.master.public_ip
      master_private_ip = aws_instance.master.private_ip
      worker_private_ip = aws_instance.worker.private_ip
      private_key_path  = pathexpand(var.private_key_path)
    }
  )
}