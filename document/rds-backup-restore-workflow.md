# Hướng Dẫn RDS Backup & Restore Workflow với Terraform

## Tổng Quan
Workflow tự động backup/restore RDS sử dụng Terraform, **KHÔNG tốn phí snapshot storage** lâu dài.

---

## 🎯 Workflow Mới (Khuyến Nghị)

```mermaid
graph TD
    A[Tạo RDS với Terraform] --> B[RDS chạy bình thường]
    B --> C[Cần destroy RDS]
    C --> D[terraform destroy]
    D --> E[Terraform TỰ ĐỘNG tạo final snapshot]
    E --> F[RDS bị xóa]
    F --> G[Giữ snapshot trong vài ngày]
    G --> H{Cần restore?}
    H -->|Yes| I[Uncomment snapshot_identifier]
    H -->|No| J[XÓA snapshot sau 7-14 ngày]
    I --> K[terraform apply]
    K --> L[RDS restore từ snapshot]
    L --> M[XÓA snapshot ngay]
```

---

## 📝 File Cấu Hình Mới

### `terraform/9-rds.tf`

```hcl
resource "aws_db_instance" "main" {
  identifier              = "main-rds"
  
  # Restore từ snapshot (comment out khi tạo mới)
  # snapshot_identifier     = "backup-v1"
  
  # Engine settings
  engine                  = "postgres"
  engine_version          = "17"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  
  # Database credentials
  username                = "postgres"
  db_name                 = "postgres"
  manage_master_user_password = true
  
  # Network settings
  port                    = 5432
  publicly_accessible     = true
  
  # Backup settings
  backup_retention_period = 7  # Giữ automated backup 7 ngày (FREE)
  backup_window          = "03:00-04:00"  # Backup lúc 3-4 giờ sáng
  maintenance_window     = "Mon:04:00-Mon:05:00"
  
  # Snapshot settings
  skip_final_snapshot       = false  # ✅ TẠO snapshot khi destroy
  final_snapshot_identifier = "main-rds-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  
  db_subnet_group_name    = aws_db_subnet_group.main.name
  vpc_security_group_ids  = [aws_security_group.rds_public.id]

  tags = {
    Name = "main-rds"
  }
  
  lifecycle {
    ignore_changes = [
      final_snapshot_identifier
    ]
  }
}
```

---

## 🔥 Các Tính Năng Mới

### 1. **Automated Backups (FREE)**
```hcl
backup_retention_period = 7  # Giữ 7 ngày backup
backup_window          = "03:00-04:00"
```

**Chi phí:**
- ✅ **MIỄN PHÍ** cho 7 ngày backup
- ✅ Backup storage = DB size (20GB) FREE
- ✅ Có thể restore về bất kỳ thời điểm nào trong 7 ngày

### 2. **Final Snapshot khi Destroy**
```hcl
skip_final_snapshot       = false
final_snapshot_identifier = "main-rds-final-snapshot-2024-12-03-1400"
```

**Khi chạy `terraform destroy`:**
- ✅ Terraform TỰ ĐỘNG tạo snapshot
- ✅ Snapshot name có timestamp
- ✅ RDS bị xóa NHƯNG data được giữ lại
- ⚠️ Snapshot này **CÓ TÍNH PHÍ** ($1.90/tháng cho 20GB)

### 3. **Lifecycle Ignore Changes**
```hcl
lifecycle {
  ignore_changes = [final_snapshot_identifier]
}
```

**Lý do:**
- Tránh Terraform recreate RDS mỗi lần apply
- `timestamp()` thay đổi mỗi lần run → ignore để ổn định

---

## 📋 Workflow Chi Tiết

### Scenario 1: Tạo RDS Mới Lần Đầu

```powershell
# Bước 1: Ensure snapshot_identifier bị comment
# File: 9-rds.tf
# snapshot_identifier = "backup-v1"  # ← Comment dòng này

# Bước 2: Apply Terraform
cd terraform
terraform apply -auto-approve

# Bước 3: Đợi RDS tạo xong (~10-15 phút)
# Bước 4: Lấy password từ Secrets Manager
aws secretsmanager list-secrets --region ap-southeast-1

# Bước 5: Update Kubernetes secret và restart pods
```

---

### Scenario 2: Destroy RDS (Tự Động Tạo Snapshot)

```powershell
# Bước 1: Destroy RDS
cd terraform
terraform destroy -target=aws_db_instance.main -auto-approve

# Output sẽ hiển thị:
# aws_db_instance.main: Creating final snapshot: main-rds-final-snapshot-2024-12-03-1400
# aws_db_instance.main: Destruction complete after 5m

# Bước 2: Kiểm tra snapshot đã tạo
aws rds describe-db-snapshots `
  --db-snapshot-identifier main-rds-final-snapshot-2024-12-03-1400 `
  --region ap-southeast-1

# Bước 3: Ghi chú snapshot name để restore sau
# Snapshot: main-rds-final-snapshot-2024-12-03-1400
```

**Kết quả:**
- ✅ RDS đã bị xóa
- ✅ Snapshot được tạo tự động
- ⚠️ Snapshot đang tính phí $1.90/tháng

---

### Scenario 3: Restore RDS từ Snapshot

```powershell
# Bước 1: Uncomment và set snapshot_identifier
# File: 9-rds.tf
snapshot_identifier = "main-rds-final-snapshot-2024-12-03-1400"

# Bước 2: Comment out username, password, db_name
# username                = "postgres"  # ← Comment
# db_name                 = "postgres"  # ← Comment
# manage_master_user_password = true    # ← Comment

# Bước 3: Apply Terraform
cd terraform
terraform apply -auto-approve

# Bước 4: Đợi RDS restore (~10-15 phút)

# Bước 5: Password giữ nguyên từ snapshot cũ
# Dùng password cũ để connect hoặc reset mới

# Bước 6: XÓA SNAPSHOT NGAY để tránh tốn phí
aws rds delete-db-snapshot `
  --db-snapshot-identifier main-rds-final-snapshot-2024-12-03-1400 `
  --region ap-southeast-1
```

**Kết quả:**
- ✅ RDS đã restore với data cũ
- ✅ Snapshot đã xóa → DỪNG tính phí
- ✅ Tiết kiệm $1.90/tháng

---

### Scenario 4: Tạo Manual Snapshot (Trước Major Changes)

```powershell
# Option A: Dùng AWS CLI (Khuyến nghị)
aws rds create-db-snapshot `
  --db-instance-identifier main-rds `
  --db-snapshot-identifier main-rds-before-migration-2024-12-03 `
  --region ap-southeast-1

# Option B: Uncomment resource trong 9-rds.tf
# Trong file 9-rds.tf, uncomment:
resource "aws_db_snapshot" "manual_backup" {
  db_instance_identifier = aws_db_instance.main.identifier
  db_snapshot_identifier = "main-rds-manual-2024-12-03-1400"
  
  tags = {
    Name = "Manual Backup Before Migration"
  }
}

# Sau đó apply
terraform apply -auto-approve
```

**Lưu ý:**
- ⚠️ Manual snapshot **CÓ TÍNH PHÍ** ngay
- ✅ Nên xóa sau khi migration thành công
- ✅ Chỉ dùng cho các thay đổi quan trọng

---

## 💰 So Sánh Chi Phí

### Workflow Cũ (Dùng Manual Snapshot)

| Hành động | Chi phí |
|-----------|---------|
| Tạo manual snapshot | $0 (one-time) |
| Giữ snapshot 1 tháng | $1.90 |
| Giữ snapshot 1 năm | $22.80 |
| Restore từ snapshot | $0 |
| **Tổng/năm** | **$22.80** 💸 |

### Workflow Mới (Dùng Final Snapshot)

| Hành động | Chi phí |
|-----------|---------|
| Automated backups (7 ngày) | $0 (FREE) |
| Destroy → final snapshot | $0 (one-time) |
| Giữ snapshot 7-14 ngày | ~$0.50 |
| Restore từ snapshot | $0 |
| Xóa snapshot ngay | $0 |
| **Tổng** | **~$0.50** ✅ |

**Tiết kiệm: $22.30/năm** (96% giảm!)

---

## ⚙️ Settings Giải Thích

### 1. `backup_retention_period = 7`
- Giữ automated backups 7 ngày
- **MIỄN PHÍ** cho backup storage = DB size
- Có thể restore về bất kỳ thời điểm nào (Point-in-Time Recovery)

### 2. `backup_window = "03:00-04:00"`
- Backup lúc 3-4 giờ sáng (UTC)
- Chọn giờ ít traffic để tránh ảnh hưởng performance

### 3. `maintenance_window = "Mon:04:00-Mon:05:00"`
- Maintenance vào thứ 2, 4-5 giờ sáng
- AWS tự động patch, upgrade trong window này

### 4. `skip_final_snapshot = false`
- **false** = TẠO snapshot khi destroy
- **true** = KHÔNG tạo snapshot (nguy hiểm!)

### 5. `final_snapshot_identifier = "...${timestamp()}"`
- Tạo snapshot name unique với timestamp
- Ví dụ: `main-rds-final-snapshot-2024-12-03-1400`

---

## 🛡️ Best Practices

### 1. **Luôn dùng Automated Backups**
```hcl
backup_retention_period = 7  # Tối thiểu 7 ngày
```

### 2. **Luôn tạo Final Snapshot khi Destroy**
```hcl
skip_final_snapshot = false
```

### 3. **Xóa Snapshot sau khi Restore thành công**
```powershell
# Sau khi verify data OK
aws rds delete-db-snapshot --db-snapshot-identifier <snapshot-name>
```

### 4. **Manual Snapshot chỉ khi cần**
- Trước major database migration
- Trước upgrade PostgreSQL version
- Trước thay đổi schema lớn

### 5. **Retention Policy**
```
Automated backups: 7 ngày (FREE)
Final snapshot: Xóa sau 7-14 ngày
Manual snapshot: Xóa ngay sau khi không cần
```

---

## 📊 Checklist Workflow

### Khi Destroy RDS:
- [ ] Verify automated backups đang bật
- [ ] Ensure `skip_final_snapshot = false`
- [ ] Run `terraform destroy`
- [ ] Verify final snapshot đã tạo
- [ ] Ghi chú snapshot name

### Khi Restore RDS:
- [ ] Uncomment `snapshot_identifier` trong 9-rds.tf
- [ ] Comment out `username`, `password`, `db_name`
- [ ] Run `terraform apply`
- [ ] Đợi RDS restore hoàn tất
- [ ] Verify data integrity
- [ ] **XÓA snapshot ngay** để dừng tính phí

### Định Kỳ:
- [ ] Kiểm tra list snapshots: `aws rds describe-db-snapshots`
- [ ] Xóa snapshots cũ không dùng
- [ ] Monitor backup storage costs
- [ ] Test restore process (quarterly)

---

## 🚨 Cảnh Báo

1. **KHÔNG set `skip_final_snapshot = true` trong production**
   - Nếu destroy nhầm → mất hết data!

2. **XÓA snapshot sau khi restore thành công**
   - Tránh lãng phí $1.90/tháng

3. **Automated backups chỉ tồn tại khi RDS còn chạy**
   - Khi destroy RDS → automated backups bị xóa
   - Final snapshot là cách duy nhất giữ data

4. **Không restore snapshot quá cũ**
   - Snapshot > 6 tháng có thể incompatible với engine version mới

---

## 📚 Tài Liệu Tham Khảo

- [AWS RDS Automated Backups](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_WorkingWithAutomatedBackups.html)
- [Terraform aws_db_instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance)
- [RDS Snapshot Pricing](https://aws.amazon.com/rds/postgresql/pricing/)

---

**Tóm tắt:** Workflow mới giúp bạn tiết kiệm **$22.30/năm** (~96%) so với giữ manual snapshot lâu dài! 🎉
