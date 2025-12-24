#!/bin/bash

# Tải xuống phiên bản kubectl cũ hơn 1 version so với bản mới nhất
curl -LO "https://s3.us-west-2.amazonaws.com/amazon-eks/1.30.2/2024-07-12/bin/linux/amd64/kubectl"

# Gán quyền thực thi cho kubectl
chmod +x ./kubectl

# Tạo thư mục bin trong $HOME nếu chưa có và sao chép kubectl vào đó
mkdir -p $HOME/bin && cp ./kubectl $HOME/bin/kubectl

# Thiết lập biến PATH để bao gồm thư mục bin
export PATH=$HOME/bin:$PATH

# Thêm PATH vào ~/.bashrc để sử dụng cho các lần đăng nhập sau
echo 'export PATH=$HOME/bin:$PATH' >> ~/.bashrc

# Cài đặt yum-utils và shadow-utils (yêu cầu cho Terraform)
sudo yum install -y yum-utils shadow-utils

# Thêm repo HashiCorp để cài đặt Terraform
sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo

# Cài đặt Terraform
sudo yum -y install terraform

# Kiểm tra phiên bản của kubectl
kubectl version --client

# Kiểm tra phiên bản của Terraform
terraform -version
