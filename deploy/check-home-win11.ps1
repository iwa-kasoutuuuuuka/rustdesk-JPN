# 自宅 Windows 11 サーバー ワンクリック稼働＆セキュリティ診断スクリプト（読み取り専用）

$ErrorActionPreference = "Continue"
$DeployDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$EnvFile = Join-Path $DeployDir ".env"

$PassCount = 0
$WarnCount = 0
$FailCount = 0

function Report-Ok([string]$Msg) {
    $script:PassCount++
    Write-Host "[OK]   $Msg" -ForegroundColor Green
}

function Report-Warn([string]$Msg) {
    $script:WarnCount++
    Write-Host "[WARN] $Msg" -ForegroundColor Yellow
}

function Report-Fail([string]$Msg) {
    $script:FailCount++
    Write-Host "[FAIL] $Msg" -ForegroundColor Red
}

Write-Host "=== RustDesk-JPN 自宅サーバー診断 ===" -ForegroundColor Cyan

# 1. deploy/.env と設定値
$Domain = ""
if (-not (Test-Path $EnvFile)) {
    Report-Fail "deploy/.env が見つかりません。"
} else {
    $envLines = Get-Content $EnvFile
    $getEnv = {
        param([string]$k)
        $m = $envLines | Where-Object { $_ -match "^$k=(.*)$" } | Select-Object -First 1
        if ($m -match "^$k=(.*)$") { return $Matches[1].Trim().Trim('"').Trim("'") }
        return ""
    }
    $Domain = & $getEnv "PUBLIC_DOMAIN"
    $Cid = & $getEnv "GOOGLE_CLIENT_ID"
    $Csec = & $getEnv "GOOGLE_CLIENT_SECRET"

    if ([string]::IsNullOrWhiteSpace($Domain) -or $Domain -eq "your-pc.your-tailnet.ts.net" -or $Domain -notmatch '^[A-Za-z0-9.-]+(:[0-9]{1,5})?$') {
        Report-Fail "PUBLIC_DOMAIN が未設定または不正です: '$Domain'"
    } else {
        Report-Ok "PUBLIC_DOMAIN = $Domain"
    }
    if ([string]::IsNullOrWhiteSpace($Cid) -or [string]::IsNullOrWhiteSpace($Csec)) {
        Report-Fail "GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET が未設定です。"
    } else {
        Report-Ok "Google OAuth 認証情報が設定されています。"
    }
}

# 2. 公開鍵分離チェック
$PubOnlyFile = Join-Path $DeployDir "data-pub\id_ed25519.pub"
$LeakedPrivFile = Join-Path $DeployDir "data-pub\id_ed25519"
if (Test-Path $LeakedPrivFile) {
    Report-Fail "data-pub に秘密鍵 (id_ed25519) が存在します！削除してください。"
} else {
    Report-Ok "秘密鍵は API コンテナから隔離されています。"
}
if (Test-Path $PubOnlyFile) {
    Report-Ok "公開鍵 (data-pub/id_ed25519.pub) が存在します。"
} else {
    Report-Warn "data-pub/id_ed25519.pub がまだありません（start-home-win11.ps1 を実行してください）。"
}

# 3. Docker コンテナ稼働状態
if (Get-Command docker -ErrorAction SilentlyContinue) {
    $expected = @("rustdesk-jpn-hbbs", "rustdesk-jpn-hbbr", "rustdesk-jpn-api", "rustdesk-jpn-caddy")
    $running = docker ps --format "{{.Names}}" 2>$null
    if ($LASTEXITCODE -ne 0) {
        Report-Fail "Docker デーモンに接続できません。Docker Desktop が起動しているか確認してください。"
    } else {
        foreach ($name in $expected) {
            if ($running -contains $name) {
                Report-Ok "コンテナ稼働中: $name"
            } else {
                Report-Fail "コンテナ停止中または未作成: $name"
            }
        }
    }
} else {
    Report-Warn "docker コマンドが見つかりません。"
}

# 4. Tailscale Funnel 状態と HTTPS 応答ヘッダー
if (Get-Command tailscale -ErrorAction SilentlyContinue) {
    $funnelOut = tailscale funnel status 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -and ($funnelOut -match "8080" -or $funnelOut -match "https://")) {
        Report-Ok "Tailscale Funnel 公開設定を検出しました。"
    } else {
        Report-Warn "Tailscale Funnel の有効化が確認できません（tailscale funnel --bg 8080）。"
    }
} else {
    Report-Warn "tailscale コマンドが見つかりません。"
}

if (-not [string]::IsNullOrWhiteSpace($Domain) -and (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
    $hdr = curl.exe -sSI --max-time 8 -H "Accept-Encoding: gzip" "https://$Domain/webclient/" 2>$null | Out-String
    if ($hdr -match "HTTP/") {
        if ($hdr -match "(?i)X-Content-Type-Options:\s*nosniff") {
            Report-Ok "HTTPS セキュリティヘッダー (X-Content-Type-Options) を確認しました。"
        } else {
            Report-Warn "HTTPS 応答に X-Content-Type-Options が見つかりません。"
        }
    } else {
        Report-Warn "https://$Domain/webclient/ への接続応答を確認できませんでした（外部疎通または起動中）。"
    }
}

# 5. 待受ポート監査
$exposed = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
    Where-Object { $_.LocalAddress -eq "0.0.0.0" -and $_.LocalPort -in @(8080, 21114, 21115, 21116, 21117, 21118, 21119) }
if ($exposed) {
    foreach ($p in $exposed) {
        Report-Warn "0.0.0.0 で待受中のポート検出: TCP $($p.LocalPort)（VPS モード以外では 127.0.0.1 バインド推奨）"
    }
} else {
    Report-Ok "内部ポート (8080 / 21114-21119) の 0.0.0.0 露出はありません。"
}

# 6. AC 電源接続時のスリープ無効確認（常時起動 PC 向け）
if (Get-Command powercfg -ErrorAction SilentlyContinue) {
    $powerOut = powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 2>$null | Out-String
    $acMatch = [regex]::Match($powerOut, "(?im)^[^\r\n]*\bAC\b[^\r\n]*:\s*(0x[0-9a-f]+)")
    if ($acMatch.Success) {
        if ([Convert]::ToInt32($acMatch.Groups[1].Value, 16) -eq 0) {
            Report-Ok "AC 電源接続時のスリープは無効です（常時稼働 OK）。"
        } else {
            Report-Warn "AC 電源接続時のスリープが有効です（外出中の切断防止に powercfg /change standby-timeout-ac 0 を推奨）。"
        }
    } else {
        Report-Warn "AC スリープ設定を自動判別できませんでした（設定 > 電源とスリープ で「なし」を確認してください）。"
    }
}

Write-Host ""
Write-Host "診断完了: OK=$PassCount / WARN=$WarnCount / FAIL=$FailCount" -ForegroundColor Cyan
if ($FailCount -gt 0) {
    exit 1
}
