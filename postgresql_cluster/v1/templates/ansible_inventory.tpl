[pg]
%{ for index, ip in pg_nodes ~}
pg-node-${index} ansible_host=${ip}
%{ endfor ~}

[pg-etcd]
%{ for index, ip in pg_nodes ~}
pg-node-${index} ansible_host=${ip}
%{ endfor ~}
pg-node-2 ansible_host=${additional_etcd_ip}

[all:vars]
aws_region=${aws_region}
aws_s3_bucket=${aws_s3_bucket}
etcd_initital_cluster_token=${etcd_initital_cluster_token}
etcd_data_dir=${etcd_data_dir}
patroni_cluster_name=${patroni_cluster_name}
patroni_config_path=${patroni_config_path}
haproxy_config_path=${haproxy_config_path}
haproxy_max_connections=${haproxy_max_connections}
pgbackrest_config_path=${pgbackrest_config_path}
replicator_pass=${replicator_pass}
postgres_pass=${postgres_pass}
pg_admin_user=${pg_admin_user}
pg_admin_pass=${pg_admin_pass}
pg_app_user=${pg_app_user}
pg_app_pass=${pg_app_pass}
pgb_max_connections=${pgb_max_connections}
pgb_default_pool_size=${pgb_default_pool_size}
db_cluster_type=${db_cluster_type}
primary_tuning_path=${primary_tuning_path}
replica_tuning_path=${replica_tuning_path}
mount_storage_path=${mount_storage_path}
max_connections=${max_connections}
max_worker_processes=${max_worker_processes}