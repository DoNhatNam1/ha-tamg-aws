# Hướng Dẫn Sử Dụng aws_db_snapshot Resource

## 🎯 Cách Hoạt Động

File `9-rds.tf` hiện tại có 2 phần:

### 1. RDS Instance
```hcl
resource "aws_db_instance" "main" {
  identifier = "main-rds"
  # snapshot_identifier = aws_db_snapshot.backup.id  # Comment out
  ...
}
```

### 2. Snapshot Resource (Commented)
```hcl
# resource "aws_db_snapshot" "backup" {
#   db_instance_identifier = aws_db_instance.main.identifier
#   db_snapshot_identifier = "backup-v1"
# }
```

---

## 📋 Workflow Sử Dụng

### **Scenario 1: Tạo RDS Mới Lần Đầu**

**File: `9-rds.tf`**
```hcl
resource "aws_db_instance" "main" {
  identifier = "main-rds"
  
  # ✅ COMMENT dòng này khi tạo mới
  # snapshot_identifier = aws_db_snapshot.backup.id
  
  # ✅ UNCOMMENT để set credentials
  username                = "postgres"
  db_name                 = "postgres"
  manage_master_user_password = true
  ...
}

# ✅ COMMENT toàn bộ resource này
# resource "aws_db_snapshot" "backup" {
#   ...
# }
```

**Commands:**
```powershell
cd terraform
terraform apply -auto-approve
```

**Kết quả:**
- ✅ RDS được tạo với credentials mới
- ✅ Password auto-generated trong Secrets Manager

---

### **Scenario 2: Tạo Snapshot Trước Khi Thay Đổi Lớn**

**File: `9-rds.tf`**
```hcl
resource "aws_db_instance" "main" {
  # ...existing code...
}

# ✅ UNCOMMENT resource này
resource "aws_db_snapshot" "backup" {
  db_instance_identifier = aws_db_instance.main.identifier
  db_snapshot_identifier = "backup-v1"
  
  tags = {
    Name = "Manual Backup V1"
    CreatedBy = "Terraform"
  }
}
```

**Commands:**
```powershell
cd terraform
terraform apply -auto-approve
```

**Output:**
```
aws_db_snapshot.backup: Creating...
aws_db_snapshot.backup: Still creating... [1m0s elapsed]
aws_db_snapshot.backup: Creation complete after 5m23s
```

**Kết quả:**
- ✅ Snapshot `backup-v1` được tạo
- ⚠️ Snapshot **BẮT ĐẦU TÍNH PHÍ** ($1.90/tháng cho 20GB)

---

### **Scenario 3: Destroy RDS (Giữ Snapshot)**

**Option A: Destroy chỉ RDS, giữ snapshot**

```powershell
# Destroy chỉ RDS instance
terraform destroy -target=aws_db_instance.main -auto-approve
```

**Kết quả:**
- ✅ RDS bị xóa
- ✅ Snapshot `backup-v1` vẫn còn (do là resource riêng)
- ⚠️ Snapshot tiếp tục tính phí

**Option B: Destroy cả RDS và snapshot**

```powershell
# Destroy cả hai
terraform destroy -auto-approve
```

**Kết quả:**
- ✅ RDS bị xóa
- ✅ Snapshot `backup-v1` cũng bị xóa
- ✅ Dừng tính phí ngay

---

### **Scenario 4: Restore RDS từ Snapshot**

**Bước 1: Update `9-rds.tf`**

```hcl
resource "aws_db_instance" "main" {
  identifier = "main-rds"
  
  # ✅ UNCOMMENT và reference snapshot resource
  snapshot_identifier = aws_db_snapshot.backup.id
  
  # Engine settings
  engine         = "postgres"
  engine_version = "17"
  ...
  
  # ❌ COMMENT OUT credentials (lấy từ snapshot)
  # username                = "postgres"
  # db_name                 = "postgres"
  # manage_master_user_password = true
}

# ✅ GIỮ NGUYÊN snapshot resource
resource "aws_db_snapshot" "backup" {
  db_instance_identifier = aws_db_instance.main.identifier
  db_snapshot_identifier = "backup-v1"
  
  tags = {
    Name = "Manual Backup V1"
  }
}
```

**Bước 2: Apply**

```powershell
cd terraform
terraform apply -auto-approve
```

**Kết quả:**
- ✅ RDS được restore từ snapshot
- ✅ Password giữ nguyên từ snapshot cũ
- ✅ Tất cả data được restore

**Bước 3: Xóa snapshot sau khi restore thành công**

```hcl
# Comment lại snapshot resource sau khi restore
# resource "aws_db_snapshot" "backup" {
#   ...
# }

# Comment snapshot_identifier trong RDS
resource "aws_db_instance" "main" {
  # snapshot_identifier = aws_db_snapshot.backup.id
  ...
}
```

```powershell
# Apply để xóa snapshot
terraform apply -auto-approve
```

**Kết quả:**
- ✅ Snapshot bị xóa
- ✅ RDS vẫn chạy bình thường
- ✅ Dừng tính phí snapshot

---

## 💡 Ưu Điểm Của Cách Này

### 1. **Terraform Quản Lý Toàn Bộ**
```hcl
# Tất cả trong 1 file Terraform
resource "aws_db_instance" "main" { ... }
resource "aws_db_snapshot" "backup" { ... }
```

### 2. **Reference Snapshot Dễ Dàng**
```hcl
snapshot_identifier = aws_db_snapshot.backup.id
# Không cần hardcode snapshot name
```

### 3. **Destroy An Toàn**
```powershell
# Destroy chỉ RDS, giữ snapshot
terraform destroy -target=aws_db_instance.main

# Destroy cả hai khi không cần
terraform destroy
```

### 4. **State Management**
- Terraform track snapshot trong state
- Biết snapshot có tồn tại không
- Tránh conflict với manual snapshots

---

## ⚠️ Lưu Ý Quan Trọng

### 1. **Circular Dependency Issue**

**VẤN ĐỀ:**
```hcl
resource "aws_db_snapshot" "backup" {
  db_instance_identifier = aws_db_instance.main.identifier  # Cần RDS tồn tại
}

resource "aws_db_instance" "main" {
  snapshot_identifier = aws_db_snapshot.backup.id  # Cần snapshot tồn tại
}
```

→ **Lỗi:** Circular dependency!

**GIẢI PHÁP:**
- Bước 1: Tạo RDS KHÔNG dùng snapshot (comment `snapshot_identifier`)
- Bước 2: Uncomment `aws_db_snapshot` để tạo snapshot
- Bước 3: Khi restore, uncomment `snapshot_identifier`

### 2. **Snapshot Phải Tồn Tại Trước Khi Reference**

```hcl
# ❌ SAI: Reference snapshot chưa tồn tại
resource "aws_db_instance" "main" {
  snapshot_identifier = aws_db_snapshot.backup.id  # backup chưa được tạo
}
```

**Đúng:**
1. Tạo snapshot trước (uncomment resource)
2. Apply để tạo snapshot
3. Sau đó mới reference trong RDS

### 3. **Không Thể Restore Ngay Lập Tức**

**Workflow đúng:**
```
Ngày 1: Tạo RDS
Ngày 2: Tạo snapshot (uncomment resource)
Ngày 3: Destroy RDS
Ngày 4: Restore từ snapshot (uncomment snapshot_identifier)
```

**KHÔNG thể:**
```
Ngày 1: Tạo RDS + snapshot + restore cùng lúc → LỖI!
```

---

## 📊 So Sánh Với Cách Khác

### Cách 1: Dùng `aws_db_snapshot` Resource (Hiện tại)

**Ưu điểm:**
- ✅ Terraform quản lý toàn bộ
- ✅ Reference snapshot dễ dàng
- ✅ Destroy có kiểm soát

**Nhược điểm:**
- ❌ Cần comment/uncomment nhiều
- ❌ Circular dependency nếu không cẩn thận
- ❌ Không tự động tạo snapshot khi destroy RDS

### Cách 2: Dùng `final_snapshot_identifier`

```hcl
resource "aws_db_instance" "main" {
  skip_final_snapshot       = false
  final_snapshot_identifier = "main-rds-final"
}
```

**Ưu điểm:**
- ✅ TỰ ĐỘNG tạo snapshot khi destroy
- ✅ Không cần resource riêng
- ✅ Đơn giản hơn

**Nhược điểm:**
- ❌ Snapshot không được Terraform quản lý
- ❌ Phải dùng AWS CLI để xóa snapshot
- ❌ Khó track snapshot trong state

### Cách 3: Dùng AWS CLI Manual

```powershell
aws rds create-db-snapshot ...
```

**Ưu điểm:**
- ✅ Linh hoạt nhất
- ✅ Tạo snapshot bất cứ lúc nào

**Nhược điểm:**
- ❌ Không có Terraform tracking
- ❌ Dễ quên xóa snapshot
- ❌ Phải quản lý thủ công

---

## 🎯 Khuyến Nghị

### Dùng `aws_db_snapshot` resource KHI:
- ✅ Cần Terraform quản lý snapshot
- ✅ Cần restore nhiều lần từ cùng 1 snapshot
- ✅ Snapshot là phần của infrastructure-as-code

### Dùng `final_snapshot_identifier` KHI:
- ✅ Chỉ cần backup trước khi destroy
- ✅ Muốn workflow đơn giản
- ✅ OK với việc quản lý snapshot thủ công

### Dùng AWS CLI KHI:
- ✅ One-time backup
- ✅ Ad-hoc testing
- ✅ Không cần Terraform tracking

---

## 🛠️ Example Workflow Hoàn Chỉnh

### Bước 1: Tạo RDS Mới
```hcl
# 9-rds.tf
resource "aws_db_instance" "main" {
  identifier = "main-rds"
  username   = "postgres"
  db_name    = "postgres"
  manage_master_user_password = true
  # snapshot_identifier = aws_db_snapshot.backup.id  # Comment
  ...
}

# resource "aws_db_snapshot" "backup" { ... }  # Comment
```

```powershell
terraform apply -auto-approve
```

### Bước 2: RDS Chạy, Insert Data
```sql
-- Insert test data
INSERT INTO users (name) VALUES ('John Doe');
```

### Bước 3: Tạo Snapshot
```hcl
# 9-rds.tf - Uncomment snapshot resource
resource "aws_db_snapshot" "backup" {
  db_instance_identifier = aws_db_instance.main.identifier
  db_snapshot_identifier = "backup-v1"
}
```

```powershell
terraform apply -auto-approve
# Đợi 5-10 phút để snapshot tạo xong
```

### Bước 4: Destroy RDS (Test)
```powershell
terraform destroy -target=aws_db_instance.main -auto-approve
```

### Bước 5: Restore RDS
```hcl
# 9-rds.tf
resource "aws_db_instance" "main" {
  identifier = "main-rds"
  snapshot_identifier = aws_db_snapshot.backup.id  # Uncomment
  
  # username = "postgres"  # Comment
  # db_name  = "postgres"  # Comment
  # manage_master_user_password = true  # Comment
  ...
}
```

```powershell
terraform apply -auto-approve
# Đợi 10-15 phút để restore
```

### Bước 6: Verify Data
```sql
SELECT * FROM users;
-- Kết quả: John Doe vẫn còn!
```

### Bước 7: Xóa Snapshot (Dừng Tính Phí)
```hcl
# 9-rds.tf - Comment snapshot resource
# resource "aws_db_snapshot" "backup" { ... }

# Comment snapshot_identifier
resource "aws_db_instance" "main" {
  # snapshot_identifier = aws_db_snapshot.backup.id
  ...
}
```

```powershell
terraform apply -auto-approve
```

**Kết quả cuối:**
- ✅ RDS chạy với data đã restore
- ✅ Snapshot đã xóa
- ✅ Chi phí: $0 cho snapshot

---

## 💰 Chi Phí

| Giai đoạn | Chi phí |
|-----------|---------|
| Tạo snapshot | $0 (one-time) |
| Giữ snapshot 1 ngày | $0.06 |
| Giữ snapshot 1 tuần | $0.44 |
| Giữ snapshot 1 tháng | $1.90 |
| Restore từ snapshot | $0 |
| Xóa snapshot | $0 |

**Khuyến nghị:** Giữ snapshot tối đa 7-14 ngày, sau đó xóa → Chi phí ~$0.44-$0.88

---

**Tóm tắt:** Cách này cho phép Terraform quản lý toàn bộ lifecycle của snapshot, nhưng cần cẩn thận về circular dependency và workflow comment/uncomment! 🎯
