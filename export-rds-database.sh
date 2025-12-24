#!/bin/bash

# =================================================================
# RDS Database Export Script
# Purpose: Export PostgreSQL database từ AWS RDS
# =================================================================

# Màu sắc cho output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Database Configuration
DB_HOST="main-rds.cxkmoiqmcwlp.ap-southeast-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="postgres"
DB_USER="postgres"
DB_PASSWORD="a0I!*j[zT5f>|[#J5y9KqBxo2>3N"

# Export Configuration
EXPORT_DIR="./database-exports"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
EXPORT_FILE="rds_export_${TIMESTAMP}.sql"
EXPORT_PATH="${EXPORT_DIR}/${EXPORT_FILE}"

echo -e "${BLUE}==================================================================${NC}"
echo -e "${GREEN}       RDS Database Export Tool${NC}"
echo -e "${BLUE}==================================================================${NC}"
echo ""
echo -e "${YELLOW}Database Info:${NC}"
echo "  Host: $DB_HOST"
echo "  Port: $DB_PORT"
echo "  Database: $DB_NAME"
echo "  User: $DB_USER"
echo ""

# Tạo thư mục export nếu chưa có
mkdir -p "$EXPORT_DIR"

# Function kiểm tra pg_dump có sẵn không
check_pgdump() {
    echo -e "${YELLOW}Kiểm tra PostgreSQL client tools...${NC}"
    
    if command -v pg_dump &> /dev/null; then
        PG_DUMP_VERSION=$(pg_dump --version)
        echo -e "${GREEN}✓ pg_dump đã được cài đặt: $PG_DUMP_VERSION${NC}"
        return 0
    else
        echo -e "${RED}✗ pg_dump chưa được cài đặt${NC}"
        echo ""
        echo -e "${YELLOW}Hướng dẫn cài đặt PostgreSQL client:${NC}"
        echo ""
        echo -e "${BLUE}Windows:${NC}"
        echo "  1. Download từ: https://www.postgresql.org/download/windows/"
        echo "  2. Hoặc dùng Chocolatey: choco install postgresql"
        echo ""
        echo -e "${BLUE}Linux (Ubuntu/Debian):${NC}"
        echo "  sudo apt-get update"
        echo "  sudo apt-get install postgresql-client"
        echo ""
        echo -e "${BLUE}macOS:${NC}"
        echo "  brew install postgresql"
        echo ""
        return 1
    fi
}

# Function test kết nối database
test_connection() {
    echo ""
    echo -e "${YELLOW}Kiểm tra kết nối tới RDS...${NC}"
    
    PGPASSWORD="$DB_PASSWORD" psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -c "SELECT version();" > /dev/null 2>&1
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Kết nối thành công!${NC}"
        return 0
    else
        echo -e "${RED}✗ Không thể kết nối tới database${NC}"
        echo ""
        echo -e "${YELLOW}Kiểm tra lại:${NC}"
        echo "  1. RDS Security Group có cho phép kết nối từ IP của bạn không?"
        echo "  2. Database credentials có đúng không?"
        echo "  3. RDS instance có đang chạy không?"
        echo ""
        return 1
    fi
}

# Function export database
export_database() {
    echo ""
    echo -e "${YELLOW}Bắt đầu export database...${NC}"
    echo "Export file: $EXPORT_PATH"
    echo ""
    
    # Export với pg_dump
    PGPASSWORD="$DB_PASSWORD" pg_dump \
        -h "$DB_HOST" \
        -p "$DB_PORT" \
        -U "$DB_USER" \
        -d "$DB_NAME" \
        -F c \
        -b \
        -v \
        -f "$EXPORT_PATH" \
        2>&1 | tee "${EXPORT_DIR}/export_${TIMESTAMP}.log"
    
    if [ ${PIPESTATUS[0]} -eq 0 ]; then
        echo ""
        echo -e "${GREEN}✓ Export thành công!${NC}"
        
        # Hiển thị thông tin file
        FILE_SIZE=$(du -h "$EXPORT_PATH" | cut -f1)
        echo ""
        echo -e "${BLUE}Export Details:${NC}"
        echo "  File: $EXPORT_PATH"
        echo "  Size: $FILE_SIZE"
        echo "  Log: ${EXPORT_DIR}/export_${TIMESTAMP}.log"
        
        return 0
    else
        echo ""
        echo -e "${RED}✗ Export thất bại!${NC}"
        echo "Xem log tại: ${EXPORT_DIR}/export_${TIMESTAMP}.log"
        return 1
    fi
}

# Function export dạng SQL plain text
export_sql() {
    local SQL_FILE="${EXPORT_DIR}/rds_export_${TIMESTAMP}.sql"
    
    echo ""
    echo -e "${YELLOW}Export dạng SQL plain text...${NC}"
    echo "SQL file: $SQL_FILE"
    echo ""
    
    PGPASSWORD="$DB_PASSWORD" pg_dump \
        -h "$DB_HOST" \
        -p "$DB_PORT" \
        -U "$DB_USER" \
        -d "$DB_NAME" \
        -f "$SQL_FILE" \
        --clean \
        --if-exists \
        2>&1
    
    if [ $? -eq 0 ]; then
        FILE_SIZE=$(du -h "$SQL_FILE" | cut -f1)
        echo -e "${GREEN}✓ SQL export thành công! (Size: $FILE_SIZE)${NC}"
        return 0
    else
        echo -e "${RED}✗ SQL export thất bại!${NC}"
        return 1
    fi
}

# Function restore instructions
show_restore_instructions() {
    echo ""
    echo -e "${BLUE}==================================================================${NC}"
    echo -e "${GREEN}       Hướng Dẫn Restore Database${NC}"
    echo -e "${BLUE}==================================================================${NC}"
    echo ""
    echo -e "${YELLOW}1. Restore từ custom format (.sql binary):${NC}"
    echo "   PGPASSWORD='your_password' pg_restore \\"
    echo "     -h <new_host> \\"
    echo "     -p 5432 \\"
    echo "     -U postgres \\"
    echo "     -d <database_name> \\"
    echo "     -v $EXPORT_FILE"
    echo ""
    echo -e "${YELLOW}2. Restore từ SQL plain text:${NC}"
    echo "   PGPASSWORD='your_password' psql \\"
    echo "     -h <new_host> \\"
    echo "     -p 5432 \\"
    echo "     -U postgres \\"
    echo "     -d <database_name> \\"
    echo "     -f rds_export_${TIMESTAMP}.sql"
    echo ""
    echo -e "${YELLOW}3. Restore vào local PostgreSQL:${NC}"
    echo "   pg_restore -d my_database $EXPORT_FILE"
    echo ""
}

# Main execution
main() {
    # Kiểm tra pg_dump
    if ! check_pgdump; then
        exit 1
    fi
    
    # Test kết nối
    if ! test_connection; then
        exit 1
    fi
    
    echo ""
    echo -e "${YELLOW}Chọn format export:${NC}"
    echo "  1) Custom format (binary, nén, khuyến nghị cho restore)"
    echo "  2) SQL plain text (có thể đọc được, dễ edit)"
    echo "  3) Cả hai"
    echo ""
    read -p "Lựa chọn [1-3]: " choice
    
    case $choice in
        1)
            export_database
            ;;
        2)
            export_sql
            ;;
        3)
            export_database
            export_sql
            ;;
        *)
            echo -e "${RED}Lựa chọn không hợp lệ${NC}"
            exit 1
            ;;
    esac
    
    # Hiển thị hướng dẫn restore
    show_restore_instructions
    
    echo ""
    echo -e "${GREEN}==================================================================${NC}"
    echo -e "${GREEN}       Export Hoàn Tất!${NC}"
    echo -e "${GREEN}==================================================================${NC}"
    echo ""
    echo -e "${YELLOW}Các file đã được lưu tại: $EXPORT_DIR${NC}"
    ls -lh "$EXPORT_DIR" | tail -n +2
    echo ""
}

# Run main
main
