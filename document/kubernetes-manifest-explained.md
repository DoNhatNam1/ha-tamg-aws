# Kiến Trúc Kubernetes Manifests

## 1. Tổng Quan Hệ Thống
```ascii
                                    ┌───────────────────────┐
                                    │   saas-enterprise     │
                                    │      namespace        │
                                    │  ┌─────────────────┐  │
     Internet         ALB Ingress   │  │      Pods       │  │
        ▲                ▲          │  │   ┌────────┐    │  │
        │     HTTPS      │          │  │   │ Pod 1  │    │  │
        └───────────────►│          │  │   └────────┘    │  │
                         │          │  │   ┌────────┐    │  │
                         └─────────►│  │   │ Pod 2  │    │  │
                                    │  │   └────────┘    │  │
                                    │  │                 │  │
                                    │  └─────────────────┘  │
                                    └───────────────────────┘
HPA Controller
    │    ▲
    │    │  Metrics
    ▼    │
  Scale   Monitor
```

## 2. Chi Tiết Các Thành Phần

### 2.1 Namespace (namespace.yml)
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: saas-enterprise-managing
```
- Tạo namespace riêng biệt cho ứng dụng
- Cô lập resources và permissions

### 2.2 ConfigMap (configmap.yml)
```yaml
data:
  NEXT_PUBLIC_SERVER_URL: "https://be.weldingstoreswebtest.com"
  ...
```
- Chứa các biến môi trường non-sensitive
- Cấu hình URLs và endpoints
- Các settings cho features

### 2.3 Secret (secret.yml)
```yaml
stringData:
  DATABASE_URI: "postgresql://..."
  PAYLOAD_SECRET: "..."
  ...
```
- Chứa thông tin nhạy cảm
- Database credentials
- API keys và secrets
- Được mã hóa trong etcd

### 2.4 Deployment (deployment.yml)
```yaml
spec:
  replicas: 2
  containers:
    - name: saas-enterprise
      image: 533267273410.dkr.ecr.ap-southeast-1.amazonaws.com/payload-cms:latest
      resources:
        requests:
          memory: "256Mi"
          cpu: "200m"
        limits:
          memory: "512Mi"
          cpu: "500m"
```
- Quản lý pod lifecycle
- Resource limits và requests
- Health checks và scaling
- Container configuration

### 2.5 Service (service.yml)
```yaml
spec:
  ports:
    - port: 80
      targetPort: 3000
  selector:
    app: saas-enterprise
```
- Load balancing giữa các pods
- Service discovery
- Stable network endpoint

### 2.6 Ingress (ingress.yml)
```yaml
spec:
  ingressClassName: alb
  rules:
    - host: be.weldingstoreswebtest.com
```
- AWS ALB integration
- SSL/TLS termination
- Domain routing
- Health checks

### 2.7 HPA (hpa.yaml)
```yaml
spec:
  minReplicas: 2
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          averageUtilization: 70
    - type: Resource
      resource:
        name: memory
        target:
          averageUtilization: 80
```
- Auto-scaling dựa trên metrics
- CPU target: 70%
- Memory target: 80%
- Scale từ 2-10 pods

## 3. Triển Khai

### 3.1 Thứ Tự Triển Khai
```bash
kubectl apply -f namespace.yml    # 1. Tạo namespace
kubectl apply -f configmap.yml    # 2. Config vars
kubectl apply -f secret.yml       # 3. Sensitive data
kubectl apply -f deployment.yml   # 4. Pod template
kubectl apply -f service.yml      # 5. Network routing
kubectl apply -f ingress.yml      # 6. External access
kubectl apply -f hpa.yaml        # 7. Auto-scaling
```

### 3.2 Kiểm Tra Triển Khai
```bash
# Kiểm tra pods
kubectl get pods -n saas-enterprise-managing

# Kiểm tra scaling
kubectl get hpa -n saas-enterprise-managing

# Xem logs
kubectl logs -f deployment/saas-enterprise -n saas-enterprise-managing

# Kiểm tra ingress
kubectl get ingress -n saas-enterprise-managing
```

## 4. Resource Limits

### 4.1 Pod Resources
- **Requests**:
  - CPU: 200m (0.2 core)
  - Memory: 256Mi
- **Limits**:
  - CPU: 500m (0.5 core)
  - Memory: 512Mi

### 4.2 Scaling Thresholds
- **CPU**: Scale khi usage > 70%
- **Memory**: Scale khi usage > 80%
- **Min Pods**: 2
- **Max Pods**: 10

## 5. Security

### 5.1 TLS/SSL
- Certificate ARN được cấu hình trong ingress
- Force redirect HTTP -> HTTPS
- SSL termination tại ALB

### 5.2 Network
- Internal service communication qua ClusterIP
- External access qua ALB
- Health check path: /health

### 5.3 Quản Lý Thông Tin Nhạy Cảm
- Credentials được lưu trữ dạng Kubernetes secrets
- Biến môi trường được inject vào pods
- Mã hóa dữ liệu nhạy cảm trong etcd

## 6. Giám Sát và Theo Dõi
- Thu thập metrics cho HPA
- Theo dõi mức sử dụng tài nguyên
- Ghi nhận các sự kiện scale pods
- Logs truy cập của ALB
- Cảnh báo khi có vấn đề