#!/bin/bash

# Danh sách các bước cần thực hiện
STEPS=("step-0" "step-2")

rm ./*.tf 

for STEP in "${STEPS[@]}"; do
  echo "Đang xử lý bước: $STEP"

  # Sao chép các file .tf từ thư mục bước vào thư mục root (nơi bạn đang chạy script)
  cp "$STEP"/*.tf .

done
  # Xóa các file .tf trong thư mục root sau khi hoàn tất các bước
  terraform destroy -auto-approve
  rm ./*.tf 

# Hoàn tất các bước
echo "Hoàn tất xóa terraform và đã xóa các file .tf trong thư mục root."
