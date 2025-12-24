#!/bin/bash

# Định nghĩa các biến cần thiết
REGION="ap-southeast-1"
ADDON_NAME="eks-pod-identity-agent"

# Chạy lệnh aws eks describe-addon-version
aws eks describe-addon-version \
  --region "$REGION" \
  --addon-name "$ADDON_NAME"

# Kiểm tra mã trạng thái của lệnh vừa chạy
if [ $? -eq 0 ]; then
  echo "Lệnh aws eks describe-addon-version đã hoàn tất thành công."
else
  echo "Lỗi: Lệnh aws eks describe-addon-version không thành công."
fi
