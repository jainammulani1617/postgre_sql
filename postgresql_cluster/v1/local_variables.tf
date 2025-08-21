locals {
  
  product = var.input.product == null ? var.global.product : var.input.product
  
  postgres = {
    source_image_ocid                           = "source_image_ocid-062df10d14676e201"
    volume_size                   = 50
    volume_type                   = "gp3"
    encrypted                     = true
    ebs_optimized                 = true
    ec2_count                     = 2
    replicator_pass               = var.input.replicator_pass
    postgres_pass                 = var.input.postgres_pass
    pg_admin_user                 = var.input.pg_admin_user
    pg_admin_pass                 = var.input.pg_admin_pass
    pg_app_user                   = var.input.pg_app_user
    pg_app_pass                   = var.input.pg_app_pass
    haproxy_max_connections       = var.input.haproxy_max_connections
    pgb_max_connections           = var.input.pgb_max_connections
    pgb_default_pool_size         = var.input.pgb_default_pool_size
    patroni_cluster_name          = var.input.patroni_cluster_name
    patroni_config_path           = "/etc/patroni/config.yml"
    haproxy_config_path           = "/etc/haproxy/haproxy.cfg"
    pgbackrest_config_path        = "/etc/pgbackrest.conf"
    monitoring_agent_config_path  = "/opt/oracle/oci-monitoring-agent/bin/config.json"
    backup_bucket_name         = "${lower(var.global.product)}-${lower(var.global.environment)}-${lower(var.input.db_cluster_type)}${var.input.db_cluster_type == "" ? "" : "-"}s3-postgres-backup"
    remoteserver_privateip        = var.input.remoteserver_privateip
    instance      = {
      name           = "${var.global.product}-${var.global.environment}-Instance-Postgres${var.input.db_cluster_type}-00<<instance_sno>>"
      root_tag_name  = "Root storage volume-${var.input.db_cluster_type}"
      storage     = {
        0 = {
          device_name = "/dev/sdf"
          volume_type = "gp3"
          volume_size = var.input.data_volume_size
          tag_name = "Data directory volume${var.input.db_cluster_type == "" ? "" : " - "}${var.input.db_cluster_type}"
        } 
        1 = {
          device_name = "/dev/sdg"
          volume_type = "gp3"
          volume_size = var.input.commitlog_volume_size
          tag_name = "WAL storage volume${var.input.db_cluster_type == "" ? "" : " - "}${var.input.db_cluster_type}"
        }
      }
    }
  }
  etcd = {
    source_image_ocid           = "source_image_ocid-062df10d14676e201"
    volume_size                 = 50
    volume_type                 = "paravirtualized"
    encrypted                   = true
    ebs_optimized               = true
    etcd_data_dir               = "/var/lib/etcd/postgresql"
    etcd_initital_cluster_token = "pg"
    instance                    = {
      name  = "${var.global.product}-${var.global.environment}-Instance-Postgres${var.input.db_cluster_type}-003"
    }
    storage                     = {
      tag_name = "Root storage volume${var.input.db_cluster_type == "" ? "" : " - "}${var.input.db_cluster_type}"
    }
  }
}