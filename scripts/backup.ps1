# Backup Postgres hằng ngày — dump cả 2 database (n8n, marketing), giữ 7 bản gần nhất.
# Chạy tay: .\scripts\backup.ps1
# Tự động: đăng ký Task Scheduler chạy hằng ngày, ví dụ:
#   schtasks /Create /SC DAILY /ST 02:00 /TN "n8n-backup" /TR "powershell -File <đường dẫn>\scripts\backup.ps1"

$ErrorActionPreference = "Stop"
$backupDir = Join-Path $PSScriptRoot "..\backups"
New-Item -ItemType Directory -Force $backupDir | Out-Null

# Đọc POSTGRES_USER từ .env (Task Scheduler không có sẵn env var này)
$envFile = Join-Path $PSScriptRoot "..\.env"
$pgUser = (Get-Content $envFile | Where-Object { $_ -match "^POSTGRES_USER=" }) -replace "^POSTGRES_USER=", ""
if (-not $pgUser) { throw "POSTGRES_USER not found in .env" }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

foreach ($db in @("n8n", "marketing")) {
    $outFile = Join-Path $backupDir "$db-$stamp.sql"
    docker exec n8n-postgres pg_dump -U $pgUser $db | Out-File -FilePath $outFile -Encoding utf8
    if ($LASTEXITCODE -ne 0) { throw "pg_dump failed for $db" }
    Write-Host "Backed up $db -> $outFile"
}

# Giữ 7 bản gần nhất mỗi database
foreach ($db in @("n8n", "marketing")) {
    Get-ChildItem $backupDir -Filter "$db-*.sql" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -Skip 7 |
        Remove-Item -Force -Confirm:$false
}
