terraform {
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 6.26.0"
    }
  }

  required_version = ">= 1.2.0"
}

provider "oci" {
  auth   = "InstancePrincipal"
  region = var.global.region
}

#-------------------------------------------------------------
# <---- RabbitMQ Instances ---->
#-------------------------------------------------------------


resource "oci_core_network_security_group" "nsg_postgres" {
  compartment_id = var.global.vm_compartment_id
  vcn_id         = var.global.vcn_id
  display_name   = "${local.product}-${var.global.environment}-NSG-Postgres"

  freeform_tags = {
    Name        = "${local.product}-${var.global.environment}-NSG-Postgres"
    Environment = var.global.environment
    Module      = local.product
    Team        = var.global.team
  }
}

resource "oci_core_network_security_group_security_rule" "nsg_rabbitmq_ssh" {
  network_security_group_id = oci_core_network_security_group.nsg_postgres.id
  direction                 = "INGRESS"
  protocol                  = "6"
  description               = "Allow SSH from bastion"

  source      = var.global.bastion_ip
  source_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = 22
      max = 22
    }
  }
}

resource "oci_core_network_security_group_security_rule" "nsg_postgres_7432" {
  for_each = toset(var.global.cidr_blocks)

  network_security_group_id = oci_core_network_security_group.nsg_postgres.id
  direction                 = "INGRESS"
  protocol                  = "6"
  description               = "Allow database connections from application"

  source      = each.value
  source_type = "CIDR_BLOCK"

  tcp_options {
    destination_port_range {
      min = 7432
      max = 7432
    }
  }
}

resource "oci_core_network_security_group_security_rule" "nsg_postgres_7000" {

  network_security_group_id = oci_core_network_security_group.nsg_postgres.id
  direction                 = "INGRESS"
  protocol                  = "6"
  description               = "Allow haproxy dashboard connections from Remote server"
  source      = [local.postgres.remoteserver_privateip]

  tcp_options {
    destination_port_range {
      min = 7000
      max = 7000
    }
  }
}

resource "oci_core_network_security_group_security_rule" "nsg_postgres_egress" {
  network_security_group_id = oci_core_network_security_group.nsg_postgres.id
  direction                 = "EGRESS"
  protocol                  = "all"
  description               = "Allow all outbound traffic"

  destination      = "0.0.0.0/0"
  destination_type = "CIDR_BLOCK"
}


 
  

resource "oci_core_instance" "ec2_etcd" {
  depends_on = [
    oci_core_network_security_group.nsg_postgres
  ]
  compartment_id = var.global.vm_compartment_id
  availability_domain = var.global.availability_domain
  key_name               = var.global.bastion_name
  source_image_ocid      = local.etcd.source_image_ocid
  shape          = var.input.etcd_instance_type
  ebs_optimized          = local.etcd.ebs_optimized
  subnet_id              = var.global.data_availability_domains
  iam_instance_profile   = var.input.instance_principals_dynamic_group
  vpc_security_group_ids = [oci_core_network_security_group.sg_postgres.id]
  root_block_device {
    volume_size = local.etcd.volume_size
    volume_type = local.etcd.volume_type
    encrypted   = local.etcd.encrypted
    tags = {
      Name         = local.etcd.storage.tag_name
      Environment  = var.global.environment
      Module       = var.global.product
      Team         = var.global.team
    }
  }
  tags = {
    Name         = local.etcd.instance.name
    Environment  = var.global.environment
    Module       = var.global.product
    Team         = var.global.team
  }
  connection {
    type        = "ssh"
    user        = var.global.bastion_user
    host        = self.private_ip
    private_key = file(var.global.bastion_key)
  }
}

resource "oci_core_instance" "ec2_postgres" {
  depends_on = [
    oci_core_network_security_group.sg_postgres
  ]
  count                  = local.postgres.ec2_count
  key_name               = var.global.bastion_name
  source_image_ocid                    = local.postgres.source_image_ocid
  shape          = var.input.pg_instance_types[count.index]
  ebs_optimized          = local.postgres.ebs_optimized
  subnet_id              = var.global.data_availability_domains[count.index]
  iam_instance_profile   = var.input.instance_principals_dynamic_group
  vpc_security_group_ids = [oci_core_network_security_group.sg_postgres.id]
  root_block_device {
    volume_size = local.postgres.volume_size
    volume_type = local.postgres.volume_type
    encrypted   = local.postgres.encrypted
    tags = {
      Name         = local.postgres.instance.root_tag_name
      Environment  = var.global.environment
      Module       = var.global.product
      Team         = var.global.team
    }
  }
  tags = {
    Name         = replace(local.postgres.instance.name, "<<instance_sno>>", tostring(count.index + 1))
    Environment  = var.global.environment
    Module       = var.global.product
    Team         = var.global.team
  }
  dynamic "ebs_block_device" {
    for_each = local.postgres.instance.storage
    content {
      device_name = ebs_block_device.value.device_name
      volume_type = ebs_block_device.value.volume_type
      volume_size = ebs_block_device.value.volume_size
      encrypted   = local.postgres.encrypted
      tags        = {
        Name      = ebs_block_device.value.tag_name
      }
    }
  }
  connection {
    type        = "ssh"
    user        = var.global.bastion_user
    host        = self.private_ip
    private_key = file(var.global.bastion_key)
  }
}

resource "oci_core_network_security_group_security_rule" "pg_comm" {
  depends_on = [ 
    oci_core_network_security_group.sg_postgres, oci_core_instance.ec2_postgres
  ]
  count             = local.postgres.ec2_count
  type              = "ingress"
  description       = "Allow postgresql inter communication"
  from_port         = 5432
  to_port           = 5432
  protocol          = "tcp"
  cidr_blocks       = [ "${oci_core_instance.ec2_postgres[count.index].private_ip}/32" ]
  security_group_id = oci_core_network_security_group.sg_postgres.id
}

resource "oci_core_network_security_group_security_rule" "etcd_comm" {
  depends_on = [ 
    oci_core_network_security_group.sg_postgres, oci_core_instance.ec2_postgres
  ]
  count             = local.postgres.ec2_count
  type              = "ingress"
  description       = "Allow etcd inter communication - PostgreSQL cluster"
  from_port         = 2379
  to_port           = 2380
  protocol          = "tcp"
  cidr_blocks       = [ "${oci_core_instance.ec2_postgres[count.index].private_ip}/32" ]
  security_group_id = oci_core_network_security_group.sg_postgres.id
}

resource "oci_core_network_security_group_security_rule" "patroni_comm" {
  depends_on = [ 
    oci_core_network_security_group.sg_postgres, oci_core_instance.ec2_postgres
  ]
  count             = local.postgres.ec2_count
  type              = "ingress"
  description       = "Allow patroni communication - PostgreSQL cluster"
  from_port         = 8008
  to_port           = 8008
  protocol          = "tcp"
  cidr_blocks       = [ "${oci_core_instance.ec2_postgres[count.index].private_ip}/32" ]
  security_group_id = oci_core_network_security_group.sg_postgres.id
}

resource "oci_core_network_security_group_security_rule" "etcd_comm_additional" {
  depends_on = [ 
    oci_core_network_security_group.sg_postgres, oci_core_instance.ec2_etcd
  ]
  type              = "ingress"
  description       = "Allow etcd inter communication - Additional etcd node"
  from_port         = 2379
  to_port           = 2380
  protocol          = "tcp"
  cidr_blocks       = [ "${oci_core_instance.ec2_etcd.private_ip}/32" ]
  security_group_id = oci_core_network_security_group.sg_postgres.id
}

resource "oci_load_balancer_backend_set" "nlb_tg_postgres" {
  name        = "${var.global.product}-${var.global.environment}-TG-PG${var.input.db_cluster_type}"
  port        = 7432
  protocol    = "TCP"
  vcn_id      = var.global.vcn_id
  tags = {
    Environment  = var.global.environment
    Module       = var.global.product
    Team         = var.global.team
  }
}

resource "oci_load_balancer_backend" "nlb_attachment_postgres" {
  depends_on = [
    oci_core_network_security_group.sg_postgres, oci_core_instance.ec2_postgres
  ]
  count            = local.postgres.ec2_count
  target_group_arn = oci_load_balancer_backend_set.nlb_tg_postgres.arn
  target_id        = "${oci_core_instance.ec2_postgres[count.index].id}"
}

resource "oci_load_balancer_load_balancer" "nlb_postgres" {
  name               = "${var.global.product}-${var.global.environment}-NLB-PG${var.input.db_cluster_type}"
  internal           = true
  load_balancer_type = "network"
  subnets            = [var.global.data_availability_domains[0],var.global.data_availability_domains[1],var.global.data_availability_domains[2]]
  
  enable_deletion_protection = true # false only when testing, because destory will not work with true

  tags = {
    Environment  = var.global.environment
    Module       = var.global.product
    Team         = var.global.team
  }
}

resource "oci_load_balancer_listener" "nlb_listener_postgres" {
  depends_on = [
    oci_load_balancer_load_balancer.nlb_postgres, oci_load_balancer_backend_set.nlb_tg_postgres
  ]
  load_balancer_arn = oci_load_balancer_load_balancer.nlb_postgres.arn
  port              = "7432"
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = oci_load_balancer_backend_set.nlb_tg_postgres.arn
  }
}

resource "oci_objectstorage_bucket" "pg_s3_bucket" {
  bucket = local.postgres.s3_backup_bucket_name
  tags = {
    Environment  = var.global.environment
    Module       = var.global.product
    Team         = var.global.team
  }
}

resource "local_file" "ansible_inventory" {
  content = templatefile(
    "${path.module}/templates/ansible_inventory.tpl",
    {
      pg_nodes = oci_core_instance.ec2_postgres.*.private_ip,
      additional_etcd_ip = oci_core_instance.ec2_etcd.private_ip,
      etcd_initital_cluster_token = local.etcd.etcd_initital_cluster_token
      etcd_data_dir = local.etcd.etcd_data_dir
      patroni_cluster_name = local.postgres.patroni_cluster_name
      patroni_config_path = local.postgres.patroni_config_path
      haproxy_config_path = local.postgres.haproxy_config_path
      pgbackrest_config_path = local.postgres.pgbackrest_config_path
      replicator_pass = local.postgres.replicator_pass
      postgres_pass = local.postgres.postgres_pass,
      pg_admin_user = local.postgres.pg_admin_user,
      pg_admin_pass = local.postgres.pg_admin_pass,
      pg_app_user = local.postgres.pg_app_user,
      pg_app_pass = local.postgres.pg_app_pass,
      pgb_max_connections = local.postgres.pgb_max_connections,
      pgb_default_pool_size = local.postgres.pgb_default_pool_size
      aws_region = var.global.region
      oci_objectstorage_bucket = local.postgres.s3_backup_bucket_name
      db_cluster_type = var.input.db_cluster_type
      haproxy_max_connections = local.postgres.haproxy_max_connections
      mount_storage_path = "${path.cwd}/postgres/scripts/mount_storage.sh"
      primary_tuning_path = "${path.cwd}/postgres/scripts/primary_tuning.sql"
      replica_tuning_path = "${path.cwd}/postgres/scripts/replica_tuning.sql"
      max_connections = var.input.max_connections
      max_worker_processes = var.input.max_worker_processes
    }
  )
  filename = "${path.root}/postgres/hosts${var.input.db_cluster_type == "" ? "" : "-"}${lower(var.input.db_cluster_type)}"
}

resource "time_sleep" "wait_30_seconds" {
  depends_on = [
    local_file.ansible_inventory, oci_load_balancer_listener.nlb_listener_postgres
  ]
  create_duration = "30s"
}

locals {
  output = {
    pg_hosts                = join(",", [for v in oci_core_instance.ec2_postgres : v.private_ip])
    additional_etcd_host    = oci_core_instance.ec2_etcd.private_ip
    nlb_dns                 = oci_load_balancer_load_balancer.nlb_postgres.dns_name
    pg_port                 = 7432
    pg_app_user             = local.postgres.pg_app_user
    pg_app_pass             = local.postgres.pg_app_pass
    pg_admin_user           = local.postgres.pg_admin_user
    pg_admin_pass           = local.postgres.pg_admin_pass
    postgres_pass           = local.postgres.postgres_pass
    replicator_pass         = local.postgres.replicator_pass
    backup_s3_bucket        = local.postgres.s3_backup_bucket_name
  }
}

locals {
  ips_cloudwatch = "${local.output.pg_hosts},${local.output.additional_etcd_host}"
}

resource "null_resource" "install_cloudwatch_agent" {
  depends_on = [
    time_sleep.wait_30_seconds
  ]
  triggers = {
    file_hash = filesha1("${path.root}/${var.input.install_cloudwatch_agent_path}")
  }
  provisioner "local-exec" {
    command = "ansible-playbook -i ${local.ips_cloudwatch}, ${path.root}/${var.input.install_cloudwatch_agent_path} --extra-vars \"target=${local.ips_cloudwatch}\" --extra-vars \"cloudwatch_agent_config_path=${local.postgres.cloudwatch_agent_config_path}\" "
  }
}

resource "null_resource" "install_etcd" {
  depends_on = [
    null_resource.install_cloudwatch_agent
  ]
  triggers = {
    file_hash = filesha1("${path.module}/ansible/install_etcd.yaml")
  }
  provisioner "local-exec" {
    command = "ansible-playbook -i ${path.root}/postgres/hosts${var.input.db_cluster_type == "" ? "" : "-"}${lower(var.input.db_cluster_type)} ${path.module}/ansible/install_etcd.yaml"
  }
}

resource "null_resource" "install_postgresql" {
  depends_on = [
    null_resource.install_etcd, local_file.ansible_inventory
  ]
  triggers = {
    file_hash = filesha1("${path.module}/ansible/install_postgres.yaml")
  }
  provisioner "local-exec" {
    command = "ansible-playbook -i ${path.root}/postgres/hosts${var.input.db_cluster_type == "" ? "" : "-"}${lower(var.input.db_cluster_type)} ${path.module}/ansible/install_postgres.yaml"
  }
}

resource "null_resource" "install_haproxy" {
  depends_on = [
    null_resource.install_postgresql, local_file.ansible_inventory
  ]
  triggers = {
    file_hash = filesha1("${path.module}/ansible/install_haproxy.yaml")
  }
  provisioner "local-exec" {
    command = "ansible-playbook -i ${path.root}/postgres/hosts${var.input.db_cluster_type == "" ? "" : "-"}${lower(var.input.db_cluster_type)} ${path.module}/ansible/install_haproxy.yaml"
  }
}

resource "null_resource" "install_pgbouncer" {
  depends_on = [
    null_resource.install_haproxy, local_file.ansible_inventory
  ]
  triggers = {
    file_hash = filesha1("${path.module}/ansible/install_pgbouncer.yaml")
  }
  provisioner "local-exec" {
    command = "ansible-playbook -i ${path.root}/postgres/hosts${var.input.db_cluster_type == "" ? "" : "-"}${lower(var.input.db_cluster_type)} ${path.module}/ansible/install_pgbouncer.yaml"
  }
}

output "input_variables" {
  depends_on = [
    null_resource.install_pgbouncer
  ]
  value = var.input
}

output "output_variables" {
  depends_on = [
    null_resource.install_pgbouncer
  ]
  value = local.output
}

output "output_variables_2" {
  depends_on = [
    null_resource.install_pgbouncer
  ]
  value = local.ips_cloudwatch
}