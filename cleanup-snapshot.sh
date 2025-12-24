#!/bin/bash

# =================================================================
# RDS Snapshot Cleanup Script
# Purpose: Xóa snapshot sau khi restore để tránh tốn phí
# =================================================================

# Màu sắc
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

SNAPSHOT_ID="backup-v1"
REGION="ap-southeast-1"

echo -e "${BLUE}==================================================================${NC}"
echo -e "${YELLOW}       RDS Snapshot Cleanup Tool${NC}"
echo -e "${BLUE}==================================================================${NC}"
echo ""

# Function kiểm tra snapshot tồn tại
check_snapshot_exists() {
    echo -e "${YELLOW}Kiểm tra snapshot: $SNAPSHOT_ID${NC}"
    
    aws rds describe-db-snapshots \
        --db-snapshot-identifier "$SNAPSHOT_ID" \
        --region "$REGION" \
        --query 'DBSnapshots[0].[DBSnapshotIdentifier,Status,AllocatedStorage,SnapshotCreateTime]' \
        --output table 2>/dev/null
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Snapshot tồn tại${NC}"
        return 0
    else
        echo -e "${RED}✗ Snapshot không tồn tại hoặc đã bị xóa${NC}"
        return 1
    fi
}

# Function tính chi phí
calculate_cost() {
    echo ""
    echo -e "${YELLOW}Tính toán chi phí snapshot...${NC}"
    
    # Lấy size của snapshot
    SNAPSHOT_SIZE=$(aws rds describe-db-snapshots \
        --db-snapshot-identifier "$SNAPSHOT_ID" \
        --region "$REGION" \
        --query 'DBSnapshots[0].AllocatedStorage' \
        --output text 2>/dev/null)
    
    if [ -n "$SNAPSHOT_SIZE" ] && [ "$SNAPSHOT_SIZE" != "None" ]; then
        # Giá snapshot storage: $0.095 per GB-month (ap-southeast-1)
        COST_PER_MONTH=$(echo "scale=2; $SNAPSHOT_SIZE * 0.095" | bc)
        COST_PER_YEAR=$(echo "scale=2; $COST_PER_MONTH * 12" | bc)
        
        echo -e "${BLUE}Snapshot size:${NC} ${SNAPSHOT_SIZE}GB"
        echo -e "${BLUE}Chi phí/tháng:${NC} \$$COST_PER_MONTH"
        echo -e "${BLUE}Chi phí/năm:${NC} \$$COST_PER_YEAR"
        echo ""
        echo -e "${RED}⚠️  Snapshot này đang tốn tiền mỗi tháng!${NC}"
    fi
}

# Function kiểm tra RDS đã restore chưa
check_rds_restored() {
    echo ""
    echo -e "${YELLOW}Kiểm tra RDS instance đã restore...${NC}"
    
    RDS_STATUS=$(aws rds describe-db-instances \
        --db-instance-identifier "main-rds" \
        --region "$REGION" \
        --query 'DBInstances[0].DBInstanceStatus' \
        --output text 2>/dev/null)
    
    if [ "$RDS_STATUS" == "available" ]; then
        echo -e "${GREEN}✓ RDS instance 'main-rds' đang chạy (status: available)${NC}"
        return 0
    elif [ -n "$RDS_STATUS" ]; then
        echo -e "${YELLOW}⚠️  RDS instance tồn tại nhưng chưa sẵn sàng (status: $RDS_STATUS)${NC}"
        echo -e "${YELLOW}   Đợi RDS available trước khi xóa snapshot${NC}"
        return 1
    else
        echo -e "${RED}✗ RDS instance chưa được restore${NC}"
        return 1
    fi
}

# Function verify data
verify_data() {
    echo ""
    echo -e "${YELLOW}Bạn có muốn verify data trước khi xóa snapshot không?${NC}"
    echo "Lệnh để test kết nối database:"
    echo ""
    echo -e "${GREEN}  kubectl exec -it deployment/saas-enterprise-app -n saas-enterprise-managing -- \\${NC}"
    echo -e "${GREEN}    psql \$DATABASE_URI -c \"SELECT version();\"${NC}"
    echo ""
    echo -e "${GREEN}  kubectl exec -it deployment/saas-enterprise-app -n saas-enterprise-managing -- \\${NC}"
    echo -e "${GREEN}    psql \$DATABASE_URI -c \"\\dt\"${NC}"
    echo ""
}

# Function xóa snapshot
delete_snapshot() {
    echo ""
    echo -e "${RED}==================================================================${NC}"
    echo -e "${RED}       CẢNH BÁO: SẮP XÓA SNAPSHOT${NC}"
    echo -e "${RED}==================================================================${NC}"
    echo ""
    echo -e "${YELLOW}Snapshot:${NC} $SNAPSHOT_ID"
    echo -e "${YELLOW}Region:${NC} $REGION"
    echo ""
    echo -e "${RED}⚠️  Sau khi xóa snapshot:${NC}"
    echo "  - KHÔNG THỂ phục hồi lại"
    echo "  - KHÔNG THỂ restore RDS từ snapshot này nữa"
    echo "  - Chi phí lưu trữ sẽ dừng ngay"
    echo ""
    echo -e "${YELLOW}Bạn CHẮC CHẮN muốn xóa snapshot này?${NC}"
    read -p "Nhập 'DELETE' để xác nhận: " confirmation
    
    if [ "$confirmation" == "DELETE" ]; then
        echo ""
        echo -e "${YELLOW}Đang xóa snapshot...${NC}"
        
        aws rds delete-db-snapshot \
            --db-snapshot-identifier "$SNAPSHOT_ID" \
            --region "$REGION"
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}✓ Snapshot đã được xóa thành công!${NC}"
            echo -e "${GREEN}✓ Chi phí lưu trữ đã dừng${NC}"
            return 0
        else
            echo -e "${RED}✗ Xóa snapshot thất bại!${NC}"
            return 1
        fi
    else
        echo -e "${YELLOW}Đã hủy xóa snapshot${NC}"
        return 1
    fi
}

# Main menu
main_menu() {
    echo -e "${BLUE}Chọn hành động:${NC}"
    echo "  1) Kiểm tra thông tin snapshot"
    echo "  2) Tính chi phí snapshot"
    echo "  3) Kiểm tra RDS đã restore"
    echo "  4) Verify data"
    echo "  5) Xóa snapshot (CẢNH BÁO: KHÔNG THỂ PHỤC HỒI)"
    echo "  6) Thoát"
    echo ""
    read -p "Lựa chọn [1-6]: " choice
    
    case $choice in
        1)
            check_snapshot_exists
            ;;
        2)
            calculate_cost
            ;;
        3)
            check_rds_restored
            ;;
        4)
            verify_data
            ;;
        5)
            if check_snapshot_exists; then
                calculate_cost
                check_rds_restored
                if [ $? -eq 0 ]; then
                    delete_snapshot
                else
                    echo ""
                    echo -e "${RED}⚠️  RDS chưa sẵn sàng. Không nên xóa snapshot ngay.${NC}"
                fi
            fi
            ;;
        6)
            echo -e "${GREEN}Thoát chương trình${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}Lựa chọn không hợp lệ${NC}"
            ;;
    esac
    
    echo ""
    echo -e "${YELLOW}Nhấn Enter để tiếp tục...${NC}"
    read
    main_menu
}

# Main execution
main() {
    # Kiểm tra AWS CLI
    if ! command -v aws &> /dev/null; then
        echo -e "${RED}✗ AWS CLI chưa được cài đặt${NC}"
        exit 1
    fi
    
    # Kiểm tra credentials
    aws sts get-caller-identity &> /dev/null
    if [ $? -ne 0 ]; then
        echo -e "${RED}✗ AWS credentials không hợp lệ${NC}"
        echo "Chạy: aws configure"
        exit 1
    fi
    
    main_menu
}

# Run
main
