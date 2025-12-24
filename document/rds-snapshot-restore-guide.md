# Hướng Dẫn Restore RDS từ Snapshot với Terraform

## Tổng Quan
File này hướng dẫn cách restore AWS RDS PostgreSQL từ snapshot sử dụng Terraform.

---

## 📸 Snapshot Hiện Tại
- **Snapshot ARN:** `arn:aws:rds:ap-southeast-1:533267273410:snapshot:backup-v1`
- **Snapshot ID:** `backup-v1`
- **Region:** `ap-southeast-1`
- **Account ID:** `533267273410`

---

## 🔧 Cấu Hình Terraform

### File: `terraform/9-rds.tf`

```hcl
resource "aws_db_instance" "main" {
  identifier              = "main-rds"
  
  # ✅ QUAN TRỌNG: Restore từ snapshot
  snapshot_identifier     = "backup-v1"
  
  # Engine settings (phải match với snapshot)
  engine                  = "postgres"
  engine_version          = "17"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  
  # Network settings
  port                    = 5432
  publicly_accessible     = true
  skip_final_snapshot     = true
  
  # ❌ KHI RESTORE TỪ SNAPSHOT, KHÔNG SET NHỮNG GIÁ TRỊ NÀY:
  # username                = "postgres"        # Lấy từ snapshot
  # db_name                 = "postgres"        # Lấy từ snapshot
  # manage_master_user_password = true          # Lấy từ snapshot
  # password                = "..."             # Lấy từ snapshot
  
  db_subnet_group_name    = aws_db_subnet_group.main.name
  vpc_security_group_ids  = [aws_security_group.rds_public.id]

  tags = {
    Name = "main-rds-restored"
  }
}
```

---

## ⚠️ Lưu Ý Quan Trọng

### 1. **Username và Password**
Khi restore từ snapshot:
- ✅ Username sẽ **GIỮ NGUYÊN** từ snapshot gốc
- ✅ Password sẽ **GIỮ NGUYÊN** từ snapshot gốc
- ❌ **KHÔNG** được set `username`, `password`, hoặc `manage_master_user_password`
- ❌ Nếu set sẽ bị lỗi: `InvalidParameterCombination`

### 2. **Database Name**
- Database name sẽ lấy từ snapshot
- Tất cả tables, data sẽ được restore y nguyên

### 3. **Engine Version**
- Engine version phải **tương thích** với snapshot
- Có thể upgrade version nhưng không downgrade
- Ví dụ: Snapshot PostgreSQL 17 → có thể restore sang 17 hoặc cao hơn

### 4. **Allocated Storage**
- Phải **≥** storage của snapshot
- Có thể tăng nhưng không giảm

---

## 🚀 Cách Thực Hiện

### Bước 1: Tạo Snapshot Trước Khi Destroy

Nếu chưa có snapshot, tạo trước khi destroy:

```powershell
# Tạo snapshot từ RDS hiện tại
aws rds create-db-snapshot `
  --db-instance-identifier main-rds `
  --db-snapshot-identifier backup-v1 `
  --region ap-southeast-1

# Chờ snapshot hoàn tất
aws rds wait db-snapshot-completed `
  --db-snapshot-identifier backup-v1 `
  --region ap-southeast-1

# Kiểm tra snapshot
aws rds describe-db-snapshots `
  --db-snapshot-identifier backup-v1 `
  --region ap-southeast-1
```

---

### Bước 2: Destroy RDS Cũ (Nếu Cần)

```powershell
cd terraform
terraform destroy -target=aws_db_instance.main -auto-approve
```

**Lưu ý:** Đảm bảo snapshot đã tạo xong trước khi destroy!

---

### Bước 3: Update Terraform Config

File `9-rds.tf` đã được update với:
```hcl
snapshot_identifier = "backup-v1"
```

---

### Bước 4: Apply Terraform để Restore

```powershell
cd terraform

# Init lại nếu cần
terraform init

# Plan để xem thay đổi
terraform plan

# Apply để tạo RDS mới từ snapshot
terraform apply -auto-approve
```

---

### Bước 5: Lấy Password Từ Snapshot

Sau khi restore, password sẽ **GIỮ NGUYÊN** như snapshot gốc.

**Option 1: Nếu bạn còn nhớ password cũ**
- Dùng password cũ để connect

**Option 2: Nếu quên password cũ**
- Reset password bằng AWS Console hoặc CLI:

```powershell
# Reset master password
aws rds modify-db-instance `
  --db-instance-identifier main-rds `
  --master-user-password "YourNewPassword123!" `
  --apply-immediately `
  --region ap-southeast-1
```

**Option 3: Lấy password từ Secrets Manager (nếu dùng manage_master_user_password)**

Kiểm tra secret:
```powershell
# List secrets
aws secretsmanager list-secrets --region ap-southeast-1

# Get secret value
aws secretsmanager get-secret-value `
  --secret-id <secret-arn> `
  --region ap-southeast-1
```

---

### Bước 6: Update Kubernetes Secret

Sau khi restore và có password, update Kubernetes secret:

```powershell
# Encode password
$PASSWORD = "your-password-here"
$ENCODED = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($PASSWORD))

# Tạo DATABASE_URI mới
$DB_HOST = "main-rds.cxkmoiqmcwlp.ap-southeast-1.rds.amazonaws.com"
$DB_USER = "postgres"
$DB_NAME = "postgres"
$DATABASE_URI = "postgresql://${DB_USER}:${PASSWORD}@${DB_HOST}:5432/${DB_NAME}"
$ENCODED_URI = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($DATABASE_URI))

# Update secret
kubectl patch secret saas-enterprise-secret `
  -n saas-enterprise-managing `
  --type='json' `
  -p="[{'op': 'replace', 'path': '/data/DATABASE_URI', 'value':'$ENCODED_URI'}]"

# Restart pods để apply secret mới
kubectl rollout restart deployment saas-enterprise-app -n saas-enterprise-managing
```

---

### Bước 7: Verify Restore

```powershell
# Kiểm tra RDS status
aws rds describe-db-instances `
  --db-instance-identifier main-rds `
  --region ap-southeast-1 `
  --query 'DBInstances[0].[DBInstanceStatus,Endpoint.Address,Engine,EngineVersion]'

# Test kết nối
kubectl exec -it deployment/saas-enterprise-app -n saas-enterprise-managing -- `
  psql $DATABASE_URI -c "SELECT version();"

# Kiểm tra data đã restore
kubectl exec -it deployment/saas-enterprise-app -n saas-enterprise-managing -- `
  psql $DATABASE_URI -c "\dt"  # List tables
```

---

## 🔄 Workflow Hoàn Chỉnh

```mermaid
graph TD
    A[RDS đang chạy] --> B[Tạo Snapshot]
    B --> C[Chờ snapshot hoàn tất]
    C --> D[Destroy RDS cũ - optional]
    D --> E[Update 9-rds.tf với snapshot_identifier]
    E --> F[Terraform apply]
    F --> G[RDS mới được restore]
    G --> H[Lấy password từ snapshot/secrets]
    H --> I[Update Kubernetes Secret]
    I --> J[Restart pods]
    J --> K[Verify data đã restore]
```

---

## 📋 Checklist

- [ ] Tạo snapshot từ RDS hiện tại
- [ ] Verify snapshot status = "available"
- [ ] Backup snapshot ARN/ID
- [ ] Update `9-rds.tf` với `snapshot_identifier`
- [ ] Comment out `username`, `password`, `db_name`, `manage_master_user_password`
- [ ] Destroy RDS cũ (nếu cần)
- [ ] Run `terraform plan` để review
- [ ] Run `terraform apply`
- [ ] Đợi RDS restore hoàn tất (~10-15 phút)
- [ ] Lấy password (từ snapshot cũ hoặc reset mới)
- [ ] Update Kubernetes secret với DATABASE_URI mới
- [ ] Restart deployment
- [ ] Test kết nối database
- [ ] Verify data đã restore đầy đủ

---

## 🛠️ Troubleshooting

### Issue 1: InvalidParameterCombination
```
Error: InvalidParameterCombination: Cannot specify user name for a restored DB Instance
```

**Giải pháp:**
- Xóa/comment các dòng: `username`, `password`, `db_name`, `manage_master_user_password`

---

### Issue 2: Snapshot Not Found
```
Error: DBSnapshotNotFoundFault
```

**Giải pháp:**
- Kiểm tra snapshot có tồn tại:
  ```powershell
  aws rds describe-db-snapshots --db-snapshot-identifier backup-v1
  ```
- Verify region đúng

---

### Issue 3: Incompatible Engine Version
```
Error: InvalidParameterValue: Cannot restore from a PostgreSQL version 17 snapshot to a PostgreSQL version 16
```

**Giải pháp:**
- Upgrade `engine_version` trong Terraform ≥ snapshot version

---

### Issue 4: Storage Too Small
```
Error: InvalidParameterValue: Allocated storage must be at least X GB
```

**Giải pháp:**
- Tăng `allocated_storage` trong Terraform

---

## 📚 Tài Liệu Tham Khảo

- [AWS RDS Restore from Snapshot](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_RestoreFromSnapshot.html)
- [Terraform aws_db_instance snapshot_identifier](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance#snapshot_identifier)
- [AWS CLI RDS Commands](https://docs.aws.amazon.com/cli/latest/reference/rds/)

---

## 💡 Tips

1. **Tạo snapshot định kỳ:**
   - Setup AWS Backup hoặc cron job để tự động tạo snapshot
   
2. **Naming convention:**
   - Đặt tên snapshot có timestamp: `backup-v1-20241203`, `backup-v2-20241204`
   
3. **Retention policy:**
   - Xóa snapshot cũ để tiết kiệm chi phí
   - Giữ lại snapshot quan trọng (before major changes)

4. **Test restore:**
   - Định kỳ test restore snapshot để verify
   - Đảm bảo data integrity

5. **Multi-region backup:**
   - Copy snapshot sang region khác cho disaster recovery
   ```powershell
   aws rds copy-db-snapshot `
     --source-db-snapshot-identifier arn:aws:rds:ap-southeast-1:533267273410:snapshot:backup-v1 `
     --target-db-snapshot-identifier backup-v1-dr `
     --region us-east-1
   ```

6. **⚠️ XÓA SNAPSHOT SAU KHI RESTORE ĐỂ TRÁNH TỐN PHÍ:**
   ```powershell
   # Xóa snapshot sau khi restore thành công
   bash cleanup-snapshot.sh
   
   # Hoặc dùng AWS CLI
   aws rds delete-db-snapshot `
     --db-snapshot-identifier backup-v1 `
     --region ap-southeast-1
   ```

---

## 💰 Chi Phí Snapshot (QUAN TRỌNG!)

### Snapshot Storage Pricing
```
Region: ap-southeast-1 (Singapore)
Giá: $0.095 per GB-month
```

### Tính Toán Chi Phí

| Database Size | Chi phí/tháng | Chi phí/năm |
|---------------|---------------|-------------|
| 20 GB | $1.90 | $22.80 |
| 50 GB | $4.75 | $57.00 |
| 100 GB | $9.50 | $114.00 |
| 500 GB | $47.50 | $570.00 |

### ⚠️ Lưu Ý Quan Trọng

1. **Manual Snapshot = TÍNH PHÍ NGAY**
   - Snapshot `backup-v1` của bạn là manual snapshot
   - Chi phí bắt đầu tính từ khi tạo
   - Giữ mãi mãi = tốn tiền mãi mãi!

2. **Automated Backups = Miễn Phí (Có Giới Hạn)**
   - RDS automated backups miễn phí bằng DB size
   - Ví dụ: DB 20GB → 20GB backup storage FREE
   - Vượt quá 20GB → tính phí phần vượt

3. **Khuyến Nghị:**
   - ✅ Dùng automated backups cho daily backups (FREE)
   - ✅ Tạo manual snapshot trước major changes
   - ✅ **XÓA manual snapshot ngay sau khi restore thành công**
   - ❌ KHÔNG giữ snapshot lâu dài trừ khi cần thiết

### Script Xóa Snapshot

File: `cleanup-snapshot.sh`

**Chức năng:**
- Kiểm tra snapshot tồn tại
- Tính chi phí snapshot
- Verify RDS đã restore
- Xóa snapshot an toàn

**Cách dùng:**
```powershell
bash cleanup-snapshot.sh
```

**Menu:**
```
1) Kiểm tra thông tin snapshot
2) Tính chi phí snapshot
3) Kiểm tra RDS đã restore
4) Verify data
5) Xóa snapshot
6) Thoát
```

### Workflow Tiết Kiệm Chi Phí

```mermaid
graph TD
    A[Tạo Snapshot] --> B[Restore RDS]
    B --> C[Verify Data]
    C --> D{Data OK?}
    D -->|Yes| E[XÓA SNAPSHOT NGAY]
    D -->|No| F[Giữ snapshot, debug]
    E --> G[Tiết kiệm $1.90/tháng]
    F --> H[Chi phí tiếp tục]
```

### Chi Phí So Sánh

| Kịch Bản | Chi Phí/Năm |
|----------|-------------|
| Giữ snapshot mãi mãi (20GB) | **$22.80** 💸 |
| Xóa snapshot sau restore | **$0** ✅ |
| **Tiết kiệm** | **$22.80** |

### Lệnh Xóa Snapshot Nhanh

**PowerShell:**
```powershell
# Kiểm tra snapshot
aws rds describe-db-snapshots `
  --db-snapshot-identifier backup-v1 `
  --region ap-southeast-1

# Xóa snapshot
aws rds delete-db-snapshot `
  --db-snapshot-identifier backup-v1 `
  --region ap-southeast-1

# Verify đã xóa
aws rds describe-db-snapshots `
  --db-snapshot-identifier backup-v1 `
  --region ap-southeast-1
# Kết quả: DBSnapshotNotFound = đã xóa thành công
```

**Bash:**
```bash
# Xóa snapshot
aws rds delete-db-snapshot \
  --db-snapshot-identifier backup-v1 \
  --region ap-southeast-1
```

---

**Lưu ý cuối:** 
- ✅ Snapshot restore giữ nguyên **TẤT CẢ data, users, permissions**
- ✅ Restore nhanh hơn nhiều so với dump/restore thủ công
- ✅ Có thể restore sang RDS instance khác (test/staging)
- ⚠️ Không thể restore về instance cũ (phải tạo instance mới)
