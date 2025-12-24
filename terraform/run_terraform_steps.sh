#!/bin/bash

# Danh sách các bước cần thực hiện
STEPS=("step-0" "step-2")

for STEP in "${STEPS[@]}"; do
  echo "Đang xử lý bước: $STEP"

  # Sao chép các file .tf từ thư mục bước vào thư mục root (nơi bạn đang chạy script)
  cp "$STEP"/*.tf .

  if [ "$STEP" == "step-0" ]; then
    # Chạy terraform init và terraform apply cho step-0
    echo "Chạy terraform init và terraform apply cho bước: $STEP"
    terraform init
    terraform apply -auto-approve

    # Hỏi người dùng nhập EKS cluster name
    echo "What is your EKS cluster name (leave empty to exit):"
    read EKS_CLUSTER_NAME

    # Nếu người dùng không nhập gì, kết thúc vòng lặp và xóa các file .tf
    if [ -z "$EKS_CLUSTER_NAME" ]; then
      echo "Không có EKS cluster name, kết thúc quá trình."
      break
    fi

    # Cập nhật kubeconfig với tên cluster từ input của người dùng
    aws eks update-kubeconfig --region ap-southeast-1 --name "$EKS_CLUSTER_NAME"
    
  elif [ "$STEP" == "step-2" ]; then
    # Chạy terraform init và terraform apply cho step-2
    echo "Chạy terraform init và terraform apply cho bước: $STEP"
    terraform init
    terraform apply -auto-approve
  else
    # Chạy terraform apply cho các bước còn lại
    echo "Chạy terraform apply cho bước: $STEP"
    terraform apply -auto-approve
  fi
  # Xóa các file .tf trong thư mục root sau khi hoàn tất từng bước
done

# Hoàn tất các bước
echo "Hoàn tất các bước và đã xóa các file .tf trong thư mục root."
