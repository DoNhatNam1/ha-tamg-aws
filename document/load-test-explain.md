# Chi Tiết Hoạt Động Của Load Test Script

## Mục Đích
Script này được thiết kế để:
- Tạo tải cao trên CPU của PayloadCMS server
- Kiểm tra khả năng auto-scaling của EKS cluster
- Duy trì hoạt động của API trong điều kiện tải cao

## Cấu Trúc Script
### 1. Hàm Tạo Request (make_requests)
```bash
make_requests() {
    local process_id=$1
    for i in {1..100}; do
        # Chạy 10 requests song song
        for j in {1..10}; do
            curl -X POST http://localhost:3000/api/graphql \
                -H "Content-Type: application/json" \
                -d '{
                    "query": "{ Posts { docs { id title } } }"
                }' &> /dev/null &
        done
        wait
        sleep 0.1
    done
}
```
**Đặc điểm:**
- Mỗi process chạy 100 lần lặp
- Mỗi lần lặp gửi 10 requests đồng thời
- Sử dụng query đơn giản để lấy danh sách posts
- Delay 0.1 giây giữa các lần lặp

### 2. Chạy Song Song Nhiều Process
```bash
for i in {1..5}; do
    make_requests $i &
done
```
**Cơ chế:**
- Tạo 5 process chạy đồng thời
- Mỗi process chạy độc lập (background)
- Tổng khối lượng:
  - 5 process
  - Mỗi process: 100 lần lặp
  - Mỗi lần lặp: 10 requests
  - Tổng số requests: 5 × 100 × 10 = 5,000

## Cách Tạo High CPU

### 1. Concurrent Requests
- Gửi nhiều requests đồng thời
- Server phải xử lý nhiều connections
- Database phải thực hiện nhiều queries

### 2. Tải Liên Tục
- Delay nhỏ (0.1s) giữa các lần lặp
- Duy trì tải cao liên tục
- Đủ thời gian để HPA phản ứng

## Kiểm Soát Và Giám Sát

### 1. Kiểm Tra Ban Đầu
```bash
curl -X POST http://localhost:3000/api/graphql \
    -H "Content-Type: application/json" \
    -d '{
        "query": "{ Posts { docs { id title } } }"
    }' | python -m json.tool
```
- Xác nhận API hoạt động trước khi test
- Thoát nếu không kết nối được

### 2. Giám Sát Quá Trình
Các lệnh cần chạy song song trong các terminal khác:
```bash
# Terminal 1: Port Forward
kubectl port-forward svc/saas-enterprise 3000:3000 -n saas-enterprise-managing

# Terminal 2: Watch HPA
watch -t kubectl get hpa -n saas-enterprise-managing

# Terminal 3: Watch Pods
watch -t kubectl get pods -n saas-enterprise-managing

# Terminal 4: Watch CPU Usage
watch -t kubectl top pods -n saas-enterprise-managing
```

## Kết Quả Mong Đợi
1. CPU Usage tăng cao (>80%)
2. HPA phát hiện tải cao
3. Pods được scale up tự động
4. API vẫn hoạt động bình thường
5. Khi dừng test, hệ thống tự scale down

## Lưu Ý
- Đảm bảo đủ resource cho cluster
- Theo dõi logs để phát hiện vấn đề
- Có thể điều chỉnh các thông số:
  - Số process (hiện tại: 5)
  - Số lần lặp (hiện tại: 100)
  - Số requests mỗi lần (hiện tại: 10)
  - Thời gian delay (hiện tại: 0.1s)