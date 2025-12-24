#!/bin/bash

make_requests() {
    local process_id=$1
    echo "Bắt đầu process $process_id"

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

echo "=== PayloadCMS Load Test ==="
echo "Kiểm tra kết nối API..."

# Kiểm tra kết nối
curl -X POST http://localhost:3000/api/graphql \
    -H "Content-Type: application/json" \
    -d '{
        "query": "{ Posts { docs { id title } } }"
    }' | python -m json.tool

if [ $? -ne 0 ]; then
    echo "Lỗi: Không thể kết nối tới API"
    exit 1
fi

echo "Bắt đầu test với 5 processes..."

# Chạy 5 processes song song
for i in {1..5}; do
    make_requests $i &
done

wait
echo "Hoàn thành load test"