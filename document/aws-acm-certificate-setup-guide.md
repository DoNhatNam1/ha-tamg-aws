# Hướng Dẫn Cấu Hình AWS ACM Certificate Cho Multiple Domains

## Tổng Quan
Để bảo vệ domain chính và các subdomain cụ thể, bạn cần tạo một ACM certificate với nhiều domain names (KHÔNG dùng wildcard để tiết kiệm chi phí).

## Các Domain Cần Bảo Vệ
Bạn sẽ thêm **từng domain cụ thể** vào certificate:
1. `nexuswebbtestfromnam.com` - Domain chính (apex domain)
2. `next-store.nexuswebbtestfromnam.com` - Subdomain cho Next Store
3. `pet-lover.nexuswebbtestfromnam.com` - Subdomain cho Pet Lover

**Lưu ý:** Không dùng wildcard `*.nexuswebbtestfromnam.com` để tránh chi phí từ nhà cung cấp domain

---

## Bước 1: Truy Cập AWS Certificate Manager (ACM)

1. Đăng nhập vào **AWS Console**: https://console.aws.amazon.com
2. Chọn region **ap-southeast-1** (Singapore) - phải khớp với region của EKS cluster
3. Tìm kiếm service: **Certificate Manager** hoặc **ACM**
4. Click vào **Certificate Manager**

---

## Bước 2: Request Certificate

1. Click nút **"Request a certificate"** hoặc **"Request"**
2. Chọn **"Request a public certificate"**
3. Click **"Next"**

---

## Bước 3: Thêm Domain Names

### Domain 1: Domain Chính
- Trong ô **"Fully qualified domain name"**, nhập: `nexuswebbtestfromnam.com`
- Click nút **"Add another name to this certificate"**

### Domain 2: Subdomain Next Store
- Trong ô mới xuất hiện, nhập: `next-store.nexuswebbtestfromnam.com`
- Click nút **"Add another name to this certificate"**

### Domain 3: Subdomain Pet Lover
- Trong ô mới xuất hiện, nhập: `pet-lover.nexuswebbtestfromnam.com`

**Kết quả:**
```
Domain name
┌─────────────────────────────────────────┐
│ nexuswebbtestfromnam.com                │
└─────────────────────────────────────────┘
┌─────────────────────────────────────────┐
│ next-store.nexuswebbtestfromnam.com     │
└─────────────────────────────────────────┘
┌─────────────────────────────────────────┐
│ pet-lover.nexuswebbtestfromnam.com      │
└─────────────────────────────────────────┘
```

**Lưu ý quan trọng:**
- ✅ ACM Certificate hoàn toàn **MIỄN PHÍ** cho bao nhiêu domain cũng được
- ✅ Không giới hạn số lượng domain names trong 1 certificate
- ✅ Tự động renew miễn phí
- ✅ Nếu sau này cần thêm subdomain (ví dụ: `admin.nexuswebbtestfromnam.com`), chỉ cần request certificate mới và thêm domain đó vào

---

## Bước 4: Chọn Validation Method

Có 2 phương pháp xác thực, khuyến nghị **DNS validation**:

### Option A: DNS Validation (Khuyến nghị)
- Chọn **"DNS validation - recommended"**
- Click **"Next"**

**Ưu điểm:**
- Tự động renew certificate
- Nhanh chóng và đơn giản
- Không cần email access

### Option B: Email Validation
- Chọn **"Email validation"**
- Cần access vào email của domain

---

## Bước 5: Add Tags (Tùy chọn)

Thêm tags để dễ quản lý:
```
Key: Name
Value: nexuswebb-wildcard-certificate

Key: Environment
Value: production

Key: Project
Value: saas-enterprise
```

Click **"Request"**

---

## Bước 6: DNS Validation (Quan Trọng)

Sau khi request, certificate sẽ có status **"Pending validation"**

### 6.1. Xem CNAME Records
1. Click vào certificate vừa tạo
2. Trong phần **"Domains"**, bạn sẽ thấy CNAME records cần thêm vào DNS

**Lưu ý:** AWS thường tối ưu hóa validation:
- Thường chỉ cần **1 CNAME record** để validate tất cả các domains cùng root domain
- Đôi khi có thể cần 2-3 CNAME records tùy vào cấu hình

**Ví dụ CNAME record:**
```
Domain: nexuswebbtestfromnam.com
CNAME Name: _a1b2c3d4e5f6g7h8.nexuswebbtestfromnam.com
CNAME Value: _i9j8k7l6m5n4o3p2.acm-validations.aws.

Domain: next-store.nexuswebbtestfromnam.com  
CNAME Name: _a1b2c3d4e5f6g7h8.nexuswebbtestfromnam.com (thường giống nhau)
CNAME Value: _i9j8k7l6m5n4o3p2.acm-validations.aws.

Domain: pet-lover.nexuswebbtestfromnam.com
CNAME Name: _a1b2c3d4e5f6g7h8.nexuswebbtestfromnam.com (thường giống nhau)
CNAME Value: _i9j8k7l6m5n4o3p2.acm-validations.aws.
```

**→ Kết quả:** Bạn chỉ cần thêm **1 CNAME record duy nhất** vào DNS để validate cả 3 domains!

### 6.2. Thêm CNAME vào DNS Provider

#### Nếu dùng Route 53:
1. Click nút **"Create records in Route 53"**
2. AWS sẽ tự động thêm CNAME records
3. Click **"Create records"**
4. Chờ 5-10 phút để validation hoàn tất

#### Nếu dùng DNS Provider khác (GoDaddy, Cloudflare, etc.):
1. Copy CNAME Name và CNAME Value
2. Đăng nhập vào DNS provider của bạn
3. Thêm CNAME record mới:
   - **Type:** CNAME
   - **Name:** `_a1b2c3d4e5f6g7h8` (bỏ phần .nexuswebbtestfromnam.com nếu provider tự thêm)
   - **Value:** `_i9j8k7l6m5n4o3p2.acm-validations.aws.`
   - **TTL:** 300 (hoặc để mặc định)

4. Lưu lại và chờ DNS propagate (5-30 phút)

---

## Bước 7: Kiểm Tra Validation Status

1. Quay lại ACM Console
2. Certificate status sẽ chuyển từ **"Pending validation"** → **"Issued"**
3. Thời gian: 5-30 phút (tùy DNS provider)

---

## Bước 8: Copy Certificate ARN

1. Click vào certificate đã được issued
2. Copy **Certificate ARN**
   ```
   arn:aws:acm:ap-southeast-1:533267273410:certificate/XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX
   ```

3. Thay thế ARN cũ trong file `lbc.yml`:
   ```yaml
   annotations:
     alb.ingress.kubernetes.io/certificate-arn: arn:aws:acm:ap-southeast-1:533267273410:certificate/NEW-CERTIFICATE-ID
   ```

---

## Bước 9: Cấu Hình DNS Records Cho Subdomains

Sau khi có certificate, bạn cần tạo DNS records để trỏ subdomain về ALB:

### 9.1. Lấy ALB DNS Name
```powershell
kubectl get ingress saas-enterprise-ingress -n saas-enterprise-managing
```

Output sẽ có **ADDRESS** (ALB DNS name):
```
k8s-saasente-saasentr-xxxxxxxxxx-yyyyyyyyyy.ap-southeast-1.elb.amazonaws.com
```

### 9.2. Tạo DNS Records

Trong DNS Provider (Route 53 hoặc khác), tạo các records:

#### Record 1: Domain Chính
```
Type: A (hoặc CNAME)
Name: @  (hoặc nexuswebbtestfromnam.com)
Value: k8s-saasente-saasentr-xxxxxxxxxx-yyyyyyyyyy.ap-southeast-1.elb.amazonaws.com
TTL: 300
```

#### Record 2: next-store subdomain
```
Type: CNAME
Name: next-store
Value: k8s-saasente-saasentr-xxxxxxxxxx-yyyyyyyyyy.ap-southeast-1.elb.amazonaws.com
TTL: 300
```

#### Record 3: pet-lover subdomain
```
Type: CNAME
Name: pet-lover
Value: k8s-saasente-saasentr-xxxxxxxxxx-yyyyyyyyyy.ap-southeast-1.elb.amazonaws.com
TTL: 300
```

**Lưu ý cho Route 53:**
- Bạn có thể sử dụng **Alias Record** thay vì CNAME cho domain chính
- Alias Record không tốn phí query

---

## Bước 10: Deploy và Test

### 10.1. Apply Kubernetes Manifest
```powershell
kubectl apply -f kubernetes/saas-tenterprise-managing/lbc.yml
```

### 10.2. Kiểm Tra Ingress
```powershell
kubectl get ingress -n saas-enterprise-managing
kubectl describe ingress saas-enterprise-ingress -n saas-enterprise-managing
```

### 10.3. Test HTTPS
Sau khi DNS propagate (5-30 phút):
```powershell
# Test domain chính
curl https://nexuswebbtestfromnam.com

# Test subdomain 1
curl https://next-store.nexuswebbtestfromnam.com

# Test subdomain 2
curl https://pet-lover.nexuswebbtestfromnam.com
```

Hoặc mở browser:
- https://nexuswebbtestfromnam.com
- https://next-store.nexuswebbtestfromnam.com
- https://pet-lover.nexuswebbtestfromnam.com

Kiểm tra SSL certificate bằng cách click vào icon khóa trên thanh địa chỉ.

---

## Troubleshooting

### Issue 1: Certificate Stuck ở "Pending validation"
**Nguyên nhân:**
- CNAME record chưa được thêm vào DNS
- CNAME record sai format
- DNS chưa propagate

**Giải pháp:**
- Kiểm tra lại CNAME record trong DNS provider
- Chờ thêm thời gian (tối đa 72 giờ)
- Dùng `nslookup` để kiểm tra DNS:
  ```powershell
  nslookup -type=CNAME _a1b2c3d4e5f6g7h8.nexuswebbtestfromnam.com
  ```

### Issue 2: SSL Error trên Browser
**Nguyên nhân:**
- Certificate ARN sai trong `lbc.yml`
- ALB chưa được tạo với certificate mới

**Giải pháp:**
- Xóa và tạo lại Ingress:
  ```powershell
  kubectl delete -f kubernetes/saas-tenterprise-managing/lbc.yml
  kubectl apply -f kubernetes/saas-tenterprise-managing/lbc.yml
  ```

### Issue 3: ALB không được tạo
**Nguyên nhân:**
- AWS Load Balancer Controller chưa được cài đặt
- Service Account permission không đúng

**Giải pháp:**
- Kiểm tra AWS LBC:
  ```powershell
  kubectl get pods -n kube-system | findstr aws-load-balancer-controller
  ```

### Issue 4: 404 Not Found
**Nguyên nhân:**
- DNS chưa trỏ về ALB
- Service/Deployment chưa ready

**Giải pháp:**
- Kiểm tra pods:
  ```powershell
  kubectl get pods -n saas-enterprise-managing
  ```
- Kiểm tra service:
  ```powershell
  kubectl get svc -n saas-enterprise-managing
  ```

---

## Best Practices

1. **Sử dụng DNS Validation:** Tự động renew, không cần can thiệp
2. **Tags:** Luôn tag certificate để dễ quản lý
3. **Monitoring:** Theo dõi expiry date (ACM tự renew nhưng nên check)
4. **Specific Domains:** Thêm từng subdomain cụ thể thay vì wildcard để tránh chi phí domain
5. **Region:** Certificate phải ở cùng region với ALB (ap-southeast-1)
6. **Thêm Domain Sau:** Nếu cần thêm subdomain mới, request certificate mới với tất cả domains (cũ + mới), sau đó update ARN trong `lbc.yml`

---

## So Sánh: Wildcard vs Specific Domains

### Option 1: Wildcard Domain (CHI PHÍ CAO)
```
❌ Phải mua wildcard domain: ~$149 USD/năm
✅ ACM Certificate: MIỄN PHÍ
✅ Bảo vệ: *.nexuswebbtestfromnam.com (unlimited subdomains)
```

### Option 2: Specific Domains (TIẾT KIỆM - KHUYẾN NGHỊ)
```
✅ Mua domain thường: ~$10-15 USD/năm
✅ ACM Certificate: MIỄN PHÍ (dù thêm bao nhiêu domain cũng free)
✅ Bảo vệ: Chỉ những subdomain bạn khai báo
✅ Thêm subdomain mới: Request cert mới (vẫn free) và update
```

**Kết luận:** Dùng specific domains tiết kiệm ~$134 USD/năm!

---

## Tài Liệu Tham Khảo

- AWS ACM Documentation: https://docs.aws.amazon.com/acm/
- Kubernetes Ingress AWS ALB: https://kubernetes-sigs.github.io/aws-load-balancer-controller/
- DNS Validation: https://docs.aws.amazon.com/acm/latest/userguide/dns-validation.html

---

## Checklist Hoàn Thành

- [ ] Request ACM certificate với 3 domains cụ thể (apex + 2 subdomains)
- [ ] Add CNAME records vào DNS provider (thường chỉ cần 1 CNAME)
- [ ] Certificate status = "Issued"
- [ ] Copy certificate ARN vào `lbc.yml`
- [ ] Tạo DNS A/CNAME records cho domain và 2 subdomains
- [ ] Apply Kubernetes manifest
- [ ] Test HTTPS trên cả 3 domains
- [ ] Verify SSL certificate trên browser

---

**Lưu ý cuối:** 
- ✅ Certificate ACM hoàn toàn **MIỄN PHÍ** và tự động renew
- ✅ Không dùng wildcard domain giúp tiết kiệm ~$134 USD/năm
- ✅ Hãy đảm bảo CNAME validation records luôn tồn tại trong DNS để certificate auto-renew thành công
- ⚠️ Nếu sau này cần thêm subdomain thứ 4, 5... chỉ cần request certificate mới (vẫn free) với tất cả domains và update ARN
