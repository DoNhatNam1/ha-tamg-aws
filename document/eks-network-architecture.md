# Kiến Trúc Mạng AWS EKS

## 1. Tổng Quan Kiến Trúc 
```ascii
┌─────────────────────────────────── VPC (10.0.0.0/16) ──────────────────────────────────┐
│                                                                                        │
│  ┌──────────── Public Subnets ─────────────┐    ┌────────── Private Subnets ────────┐  │
│  │                                         │    │                                   │  │
│  │   ┌─────┐         ┌─────────────┐       │    │    ┌────────────┐  ┌────────────┐ │  │
│  │   │ NAT │         │     ALB     │       │    │    │Worker Node1│  │Worker Node2│ │  │
│  │   └──┬──┘         └──────┬──────┘       │    │    └─────┬──────┘  └──────┬─────┘ │  │
│  │      │                   │              │    │          │                │       │  │
│  └──────┼───────────────────┼──────────────┘    │      ┌───┴────┐      ┌────┴───┐   │  │
│         │                   │                   │      │ Pod 1  │      │ Pod 2  │   │  │
│         │                   │                   │      └───┬────┘      └───┬────┘   │  │
│         │                   │                   │          │               │        │  │
│         │                   └───────────────────┼──────────┘               │        │  │
│         │                                       │                          │        │  │
│         └───────────────────────────────────────┼──────────────────────────┘        │  │
│                                                 │                                   │  │
│                                                 └───────────────────────────────────┘  │
│                                                                                        │
│                              ┌───────────────────┐                                     │
│                              │  EKS Control      │                                     │
│                              │    Plane          │                                     │
│                              └───────────────────┘                                     │
│                                                                                        │
└────────────────────────────────────────────────────────────────────────────────────────┘
                     │                                                                 
                     │                  
                     │                  
                ┌────┴────┐            
                │   IGW   │            
                └────┬────┘            
                     │                  
                     ▼                  
                  Internet
````

## Chi Tiết Các Thành Phần

### 1. VPC (10.0.0.0/16)
- **Mục đích**: Môi trường mạng riêng biệt
- **CIDR**: 10.0.0.0/16 (~65,534 IP addresses)
- **DNS**: Enabled cho internal DNS resolution

### 2. Public Subnets
- **Subnet 1**: 10.0.64.0/19 (ap-southeast-1a)
- **Subnet 2**: 10.0.96.0/19 (ap-southeast-1b)
- **Mục đích**: 
  - Chứa ALB và NAT Gateway
  - Cho phép truy cập từ internet
  - Auto-assign public IPs

### 3. Private Subnets
- **Subnet 1**: 10.0.0.0/19 (ap-southeast-1a)
- **Subnet 2**: 10.0.32.0/19 (ap-southeast-1b)
- **Mục đích**:
  - Chứa EKS worker nodes
  - Pods được deploy tại đây
  - Không có direct internet access

### 4. Internet Gateway (IGW)
- **Vị trí**: Attached to VPC
- **Mục đích**: 
  - Cho phép public subnets access internet
  - Route traffic từ internet vào ALB

### 5. NAT Gateway
- **Vị trí**: Public subnet
- **Mục đích**:
  - Cho phép pods trong private subnets access internet
  - Chỉ cho phép outbound traffic

### 6. Application Load Balancer (ALB)
- **Vị trí**: Public subnets
- **Mục đích**:
  - Phân phối traffic tới pods
  - SSL/TLS termination
  - Route traffic dựa trên rules

### 7. EKS Control Plane
- **Access**: Public và private endpoints enabled
- **Security**:
  - API server endpoint được bảo vệ
  - RBAC cho cluster access
  - Logging enabled cho audit

### 8. Worker Nodes
- **Vị trí**: Private subnets
- **Type**: t3.medium (2 vCPU, 4GB RAM)
- **Scaling**: 
  - Min: 1 node
  - Max: 5 nodes
  - Desired: 2 nodes

## 2. Luồng Traffic

### 2.1 Traffic Internet -> Pod (Inbound)
```ascii
                                   ┌───────────────────────────┐
                                   │         Region            │
                                   │    ┌──────────────────┐   │
 Internet        IGW              ALB   │   Private Subnet │   │
    ▲     HTTPS    ▲     HTTPS     ▲    │     ┌──────┐     │   │
    │─────────────►│──────────────►│    │     │ Pod  │     │   │
    │              │               │    │     └──────┘     │   │
    │              │               │    │                  │   │
    └──────────────┴───────────────┴────┴──────────────────┘   │
                                   └───────────────────────────┘
```

### 2.2 Traffic Pod -> Internet (Outbound)
```ascii
                                    ┌──────────────────────────┐
                                    │         Region           │
                                    │   ┌──────────────────┐   │
Private Subnet   NAT Gateway IGW    │   │  External        │   │
   ┌──────┐        ▲          ▲     │   │  Service         │   │
   │ Pod  │ HTTP(S)│  HTTP(S) │     │   │                  │   │
   └──────┘───────►│─────────►│     │   │                  │   │
                   │          │     │   │                  │   │
                   └──────────┴─────┴───┴──────────────────┘   │
                                    └──────────────────────────┘
```
### 2.3 Pod-to-Pod Communication (Internal)
```ascii
                                    ┌──────────────────────────┐
                                    │         Region           │
                                    │   ┌──────────────────┐   │
                                    │   │  Private Subnet  │   │
                                    │   │   ┌────────┐     │   │
                                    │   │   │ Pod A  │     │   │
                                    │   │   └───┬────┘     │   │
                                    │   │       │          │   │
                                    │   │       ▼          │   │
                                    │   │   ┌────────┐     │   │
                                    │   │   │ Pod B  │     │   │
                                    │   │   └────────┘     │   │
                                    │   │                  │   │
                                    │   └──────────────────┘   │
                                    └──────────────────────────┘
```

### 2.4 Control Plane Communication
```ascii
                                    ┌──────────────────────────┐
                                    │         Region           │
                                    │   ┌──────────────────┐   │
                                    │   │  Private Subnet  │   │
 EKS Control Plane     Node         │   │   ┌────────┐     │   │
        ▲               ▲           │   │   │  Pod   │     │   │
        │   API Server  │           │   │   └────────┘     │   │
        └───────────────┘           │   │                  │   │
                                    │   └──────────────────┘   │
                                    └──────────────────────────┘
```

## Bảo Mật

### 1. Network Security
- Security Groups cho nodes và pods
- Network Policies cho pod-to-pod communication
- NACL cho subnet-level security

### 2. Access Control
- RBAC cho Kubernetes resources
- IAM roles cho service accounts
- Pod security policies

### 3. Monitoring
- CloudWatch logs cho control plane
- Container Insights cho nodes và pods
- ALB access logs

## High Availability
- Multi-AZ deployment
- Worker nodes across AZs
- Load balancer với cross-zone balancing
- NAT Gateway có thể deploy ở multiple AZs