variable "input" {
  type = object({
    pg_instance_types = list(string),
    etcd_instance_type = string,
    db_cluster_type = string,
    instance_principals_dynamic_group = string,
    install_monitoring_agent_path = string,
    replicator_pass = string,
    postgres_pass = string,
    pg_admin_user = string,
    pg_admin_pass = string,
    pg_app_user = string,
    pg_app_pass = string,
    haproxy_max_connections = number,
    pgb_max_connections = number,
    pgb_default_pool_size = number,
    patroni_cluster_name = string,
    remoteserver_privateip = string,
    data_volume_size = number,
    commitlog_volume_size = number,
    max_connections = number,
    max_worker_processes = number
  })
}