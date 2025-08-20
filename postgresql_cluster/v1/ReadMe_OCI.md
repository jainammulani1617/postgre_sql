# PostgreSQL Cluster on OCI (converted)

This is a best-effort automated conversion of the original AWS/Terraform project to Oracle Cloud Infrastructure (OCI).
- AWS service names and resources have been mapped to their closest OCI equivalents.
- Security Groups → Network Security Groups
- VPC → VCN
- NLB/Target Groups → OCI Load Balancer, Backend Sets, and Backends
- EC2 Instances → OCI Core Instances
- S3 → Object Storage
- Availability Zones → Availability Domains

You will need to provide OCI-specific values for:
- `var.global.vcn_id` (instead of `vpc_id`)
- Subnet OCIDs for your compute instances and load balancer
- `var.compartment_ocid`
- Shapes (`shape`) and `source_image_ocid` (instead of `ami`)
- NSG IDs (`nsg_ids`) if used

Notes:
- Some IAM/monitoring steps were generalized. Replace CloudWatch/ S3 IAM with equivalent OCI policies and Management Agent as needed.
- The Ansible roles remain the same and should work on OCI compute instances.
