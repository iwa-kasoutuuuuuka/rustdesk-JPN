# 自宅 Windows 11 サーバー 鍵＆データベース バックアップスクリプト
# 対象: deploy/data (hbbs 鍵ペア) と deploy/api-data (マイパソコン一覧 DB)
#       ※ -IncludeEnv を指定すると deploy/.env（OAuth シークレット含む）も同梱します。

param(
    [switch]$IncludeEnv
)

$ErrorActionPreference = "Stop"
$DeployDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackupDir = Join-Path $DeployDir "backups"
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null

$Stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$ZipPath = Join-Path $BackupDir "rustdesk-jpn-backup-$Stamp.zip"

$Targets = @()
foreach ($rel in @("data", "api-data")) {
    $full = Join-Path $DeployDir $rel
    if (Test-Path $full) {
        $Targets += $full
    }
}

if ($IncludeEnv) {
    $EnvFile = Join-Path $DeployDir ".env"
    if (Test-Path $EnvFile) {
        $Targets += $EnvFile
    } else {
        Write-Warning "deploy/.env が見つからないためスキップします。"
    }
}

if ($Targets.Count -eq 0) {
    Write-Error "バックアップ対象 (deploy/data または deploy/api-data) が見つかりません。"
}

Compress-Archive -Path $Targets -DestinationPath $ZipPath -Force

# 鍵ファイルを含む ZIP のアクセス権限を実行ユーザーのみに制限
try {
    icacls $ZipPath /inheritance:r /grant:r "$($env:USERNAME):(R,W)" | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "バックアップ ZIP のアクセス権限設定 (icacls) をスキップしました (exit $LASTEXITCODE)。"
    }
} catch {
    Write-Warning "バックアップ ZIP のアクセス権限設定 (icacls) に失敗しました: $_"
}

Write-Host "[OK] バックアップを作成しました: $ZipPath" -ForegroundColor Green
if (-not $IncludeEnv) {
    Write-Host "  ※ .env も含める場合: .\deploy\backup-home-win11.ps1 -IncludeEnv" -ForegroundColor Gray
}
