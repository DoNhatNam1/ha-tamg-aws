#!/bin/bash

# =================================================================
# Fibonacci Load Test - Test Auto Scaling
# Endpoint: /api/fibonacci?index=44
# Purpose: Tạo CPU load cao để trigger HPA auto scaling
# =================================================================

# Màu sắc cho output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Configuration
SERVICE_URL="https://nexuswebbtestfromnam.com"
FIBONACCI_INDEX=44  # Giá trị cao để tạo CPU load
REQUESTS_PER_BATCH=20
BATCHES=50
CONCURRENT_PROCESSES=5

echo -e "${GREEN}=== Fibonacci Load Test ===${NC}"
echo "Service URL: $SERVICE_URL"
echo "Fibonacci Index: $FIBONACCI_INDEX"
echo "Concurrent Processes: $CONCURRENT_PROCESSES"
echo "Requests per batch: $REQUESTS_PER_BATCH"
echo "Total batches: $BATCHES"
echo "Expected total requests: $((CONCURRENT_PROCESSES * BATCHES * REQUESTS_PER_BATCH))"
echo ""

# Function để test kết nối
test_connection() {
    echo -e "${YELLOW}Kiểm tra kết nối API...${NC}"
    
    response=$(curl -s -w "\n%{http_code}" "$SERVICE_URL/api/fibonacci?index=10")
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n-1)
    
    if [ "$http_code" -eq 200 ]; then
        echo -e "${GREEN}✓ Kết nối thành công!${NC}"
        echo "Response: $body"
        return 0
    else
        echo -e "${RED}✗ Không thể kết nối tới API${NC}"
        echo "HTTP Code: $http_code"
        echo "Response: $body"
        return 1
    fi
}

# Function để gửi requests trong 1 process
make_requests() {
    local process_id=$1
    echo -e "${YELLOW}[Process $process_id] Bắt đầu...${NC}"
    
    local success=0
    local failed=0
    
    for batch in $(seq 1 $BATCHES); do
        # Chạy nhiều requests song song trong mỗi batch
        for req in $(seq 1 $REQUESTS_PER_BATCH); do
            {
                response=$(curl -s -w "\n%{http_code}" "$SERVICE_URL/api/fibonacci?index=$FIBONACCI_INDEX" 2>&1)
                http_code=$(echo "$response" | tail -n1)
                
                if [ "$http_code" -eq 200 ]; then
                    ((success++))
                else
                    ((failed++))
                fi
            } &
        done
        
        # Chờ tất cả requests trong batch hoàn thành
        wait
        
        # Progress update mỗi 10 batches
        if [ $((batch % 10)) -eq 0 ]; then
            echo -e "${GREEN}[Process $process_id] Completed batch $batch/$BATCHES (Success: $success, Failed: $failed)${NC}"
        fi
        
        # Delay nhỏ giữa các batch
        sleep 0.1
    done
    
    echo -e "${GREEN}[Process $process_id] Hoàn thành - Success: $success, Failed: $failed${NC}"
}

# Main execution
main() {
    # Test kết nối trước
    if ! test_connection; then
        echo -e "${RED}Dừng test do không kết nối được API${NC}"
        exit 1
    fi
    
    echo ""
    echo -e "${YELLOW}=== Bắt đầu Load Test ===${NC}"
    echo -e "${YELLOW}Mở terminal khác và chạy:${NC}"
    echo -e "${GREEN}  kubectl get hpa saas-enterprise-app-hpa -n saas-enterprise-managing --watch${NC}"
    echo -e "${GREEN}  kubectl get pods -n saas-enterprise-managing --watch${NC}"
    echo ""
    echo "Bắt đầu sau 5 giây..."
    sleep 5
    
    # Ghi lại thời gian bắt đầu
    start_time=$(date +%s)
    
    # Chạy nhiều processes song song
    for i in $(seq 1 $CONCURRENT_PROCESSES); do
        make_requests $i &
    done
    
    # Chờ tất cả processes hoàn thành
    wait
    
    # Tính thời gian
    end_time=$(date +%s)
    duration=$((end_time - start_time))
    
    echo ""
    echo -e "${GREEN}=== Load Test Hoàn Thành ===${NC}"
    echo "Thời gian: ${duration}s"
    echo ""
    echo -e "${YELLOW}Kiểm tra kết quả auto scaling:${NC}"
    echo -e "  ${GREEN}kubectl get hpa -n saas-enterprise-managing${NC}"
    echo -e "  ${GREEN}kubectl get pods -n saas-enterprise-managing${NC}"
    echo -e "  ${GREEN}kubectl top pods -n saas-enterprise-managing${NC}"
    echo ""
    echo -e "${YELLOW}Pods sẽ scale down sau vài phút khi load giảm${NC}"
}

# Run main
main
