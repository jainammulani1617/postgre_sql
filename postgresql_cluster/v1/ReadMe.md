Steps to Operate:

0. Change required variables in global_variables.tfvars & main.tf in global folder
1. Change postgres/scripts/primary_tuning.sql & ansible/scripts/replica_tuning.sql. Visit https://pgtune.leopard.in.ua/ to get the ALTER SYSTEM command
    1. DB Version : 14
    2. OS Type : Linux
    3. DB Type : Online transaction processing system
    4. RAM : According to instance type
    5. CPU : According to instance type
    Click generate & go to ALTER SYSTEM tab to get the commands
    Notes:
    1. Ignore max_connections & max_worker_processes command. These settings are controlled by patroni.
    2. max_parallel_workers should never be greater than 8 despite the recommendation
2. Execute : terrafrom apply -var-file="global_variables.tfvars"
3. Monitor the progress and make sure no errors are reported & save the output
4. Once complete, perform below checks
    1. Connect to PostgreSQL cluster via NLB using below command
        psql -h <<nlb_endpoint>> -d postgres -U CygGSPClient -p 7432 -c "select inet_server_addr();"
    2. SSH to both primary & replica nodes and run below command. It should list two nodes with appropriate master & replica
        patronictl list
    3. SSH to additional etcd node and run below commands. It should list 3 members for both command they all should be healthy.
        etcdctl member list
        etcdctl cluster-health
    4. SSH to primary node and run below command. It should list successful full backup entry
        sudo -u postgres pgbackrest info