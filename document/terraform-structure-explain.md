# Terraform Infrastructure Documentation

## Core Infrastructure (Step 0)

### VPC Configuration (2-vpc.tf)
```hcl
// filepath: terraform/step-0/2-vpc.tf
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"  # Allows for ~65,534 IP addresses
  
  enable_dns_support   = true  # Enables internal DNS
  enable_dns_hostnames = true  # Enables DNS hostnames

  tags = {
    Name = "${local.env}-main"
    "kubernetes.io/cluster/${local.eks_name}" = "shared"
  }
}
```
- CIDR block 10.0.0.0/16 cung cấp range IP lớn cho cluster
- DNS support cho phép resolve internal DNS names
- DNS hostnames cho phép instances có public DNS names
- Tags cho EKS cluster integration

### Subnet Configuration (4-subnets.tf)
```hcl
// filepath: terraform/step-0/4-subnets.tf
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = count.index == 0 ? "10.0.0.0/19" : "10.0.32.0/19"
  availability_zone = count.index == 0 ? local.zone1 : local.zone2

  tags = {
    Name                                         = "${local.env}-private-${count.index + 1}"
    "kubernetes.io/cluster/${local.eks_name}"    = "shared"
    "kubernetes.io/role/internal-elb"            = "1"
  }
}

resource "aws_subnet" "public" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = count.index == 0 ? "10.0.64.0/19" : "10.0.96.0/19"
  availability_zone = count.index == 0 ? local.zone1 : local.zone2

  map_public_ip_on_launch = true

  tags = {
    Name                                         = "${local.env}-public-${count.index + 1}"
    "kubernetes.io/cluster/${local.eks_name}"    = "shared"
    "kubernetes.io/role/elb"                     = "1"
  }
}
```
Private Subnets:
- CIDR ranges: 10.0.0.0/19 (8,190 IPs) và 10.0.32.0/19 (8,190 IPs)
- Được sử dụng cho EKS nodes
- Tag internal-elb="1" cho internal load balancers

Public Subnets:
- CIDR ranges: 10.0.64.0/19 và 10.0.96.0/19
- Auto-assign public IPs enabled
- Tag elb="1" cho external load balancers

### NAT Gateway Configuration (5-nat.tf)
```hcl
// filepath: terraform/step-0/5-nat.tf
resource "aws_eip" "nat" {
  domain = "vpc"
  tags = {
    Name = "${local.env}-nat"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "${local.env}-main"
  }

  depends_on = [aws_internet_gateway.main]
}
```
- Elastic IP cho NAT Gateway
- NAT Gateway trong public subnet đầu tiên
- Cho phép private instances access internet

### Route Tables Configuration (6-routes.tf)
```hcl
// filepath: terraform/step-0/6-routes.tf
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${local.env}-private"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${local.env}-public"
  }
}
```
Chi Tiết Route Tables:
- Private Route Table:
  - Định tuyến traffic từ private subnet ra internet qua NAT Gateway
  - Đảm bảo private resources không thể truy cập trực tiếp từ internet

- Public Route Table:
  - Định tuyến traffic từ public subnet ra internet qua Internet Gateway
  - Cho phép resources trong public subnet có thể truy cập trực tiếp từ internet

### EKS Cluster Configuration (7-eks.tf)
```hcl
// filepath: terraform/step-0/7-eks.tf
resource "aws_eks_cluster" "main" {
  name     = local.eks_name
  version  = local.eks_version
  role_arn = aws_iam_role.eks_cluster.arn

  vpc_config {
    subnet_ids              = concat(aws_subnet.private[*].id, aws_subnet.public[*].id)
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs    = ["0.0.0.0/0"]
  }

  enabled_cluster_log_types = ["api", "audit", "authenticator", "controllerManager", "scheduler"]

  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster_policy,
    aws_iam_role_policy_attachment.eks_vpc_resource_controller
  ]
}
```
Cluster Settings:
- EKS version 1.29
- Private & public endpoint access
- CloudWatch logging enabled
- IAM role với required policies

### Node Group Configuration (8-nodes.tf)
```hcl
// filepath: terraform/step-0/8-nodes.tf
resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${local.env}-main"
  node_role_arn   = aws_iam_role.eks_node_group.arn
  subnet_ids      = aws_subnet.private[*].id

  scaling_config {
    desired_size = 2
    max_size     = 5
    min_size     = 1
  }

  instance_types = ["t3.medium"]
  capacity_type  = "ON_DEMAND"

  labels = {
    role = "general"
  }

  tags = {
    Name = "${local.env}-main"
  }

  depends_on = [
    aws_iam_role_policy_attachment.eks_worker_node_policy,
    aws_iam_role_policy_attachment.eks_cni_policy,
    aws_iam_role_policy_attachment.eks_container_registry
  ]
}
```
Node Group Details:
- t3.medium instances (2 vCPU, 4GB RAM)
- Auto-scaling: 1-5 nodes
- Worker nodes in private subnets
- Required IAM policies attached

## Add-ons Configuration (Step 2)

### Helm Provider Configuration (11-helm-provider.tf)
```hcl
// filepath: terraform/step-2/11-helm-provider.tf
provider "helm" {
  kubernetes {
    host                   = aws_eks_cluster.main.endpoint
    cluster_ca_certificate = base64decode(aws_eks_cluster.main.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.main.token
  }
}
```
Cấu Hình Helm Provider:
- Kết nối tới EKS cluster thông qua endpoint
- Xác thực bằng cluster CA certificate
- Sử dụng token để authorize với API server

### Metrics Server (12-metrics-server.tf)
```hcl
// filepath: terraform/step-2/12-metrics-server.tf
resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.11.0"

  set {
    name  = "metrics.enabled"
    value = "true"
  }

  depends_on = [aws_eks_cluster.main]
}
```
- Cài đặt Metrics Server qua Helm
- Enable pod metrics collection
- Required for HPA functionality

### Pod Identity Configuration (13-pod-Identity-addon.tf)
```hcl
// filepath: terraform/step-2/13-pod-Identity-addon.tf
resource "aws_eks_addon" "pod_identity" {
  cluster_name                = aws_eks_cluster.main.name
  addon_name                 = "eks-pod-identity-agent"
  addon_version             = "v1.0.0-eksbuild.1"
  service_account_role_arn  = aws_iam_role.pod_identity.arn

  tags = {
    Name = "${local.env}-pod-identity"
  }
}
```
Tính Năng Pod Identity:
- Cho phép pods sử dụng IAM roles
- Tăng cường bảo mật cho pod credentials
- Quản lý quyền truy cập AWS services từ pods
- Tích hợp với AWS IAM cho fine-grained access control

### Cluster Autoscaler (14-cluster-autoscaler.tf)
```hcl
// filepath: terraform/step-2/14-cluster-autoscaler.tf
resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  namespace  = "kube-system"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = "9.29.0"

  set {
    name  = "autoDiscovery.clusterName"
    value = local.eks_name
  }

  set {
    name  = "awsRegion"
    value = local.region
  }
}
```
Cấu Hình Autoscaler:
- Tự động phát hiện ASGs
- Scale nodes dựa trên nhu cầu của pods
- Sử dụng node labels cho quyết định scaling

### Load Balancer Controller (15-aws-lbc.tf)
```hcl
// filepath: terraform/step-2/15-aws-lbc.tf
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "1.6.0"

  set {
    name  = "clusterName"
    value = local.eks_name
  }

  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.aws_load_balancer_controller.arn
  }
}
```
Tính Năng LBC:
- Quản lý việc tạo ALB/NLB
- Hỗ trợ tài nguyên Ingress
- Xử lý SSL/TLS termination
- Tích hợp với WAF & Shield

## Luồng Network
1. Internet -> Internet Gateway
2. IGW -> Public Subnets (ALB)
3. ALB -> Private Subnets (EKS Nodes)
4. EKS Nodes -> NAT Gateway
5. NAT Gateway -> Internet

## Các Vấn Đề Bảo Mật Cần Lưu Ý
1. Node groups chỉ nằm trong private subnets
2. Public access bị giới hạn bởi specific CIDRs
3. Control plane logging được bật
4. IAM roles tuân theo nguyên tắc least privilege
5. Network policies nên được triển khai