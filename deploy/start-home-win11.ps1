# 自宅 Windows 11 常時起動PC向け ワンクリック起動スクリプト
# 事前準備: Docker Desktop と Tailscale (無料版) をインストールしてログインしておくだけ！

$ErrorActionPreference = "Stop"
$DeployDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$EnvFile = Join-Path $DeployDir ".env"

if (-not (Test-Path $EnvFile)) {
    Copy-Item (Join-Path $DeployDir ".env.example") $EnvFile
    Write-Host "[!] deploy/.env を作成しました。GOOGLE_CLIENT_ID と GOOGLE_CLIENT_SECRET、PUBLIC_DOMAIN を記入してから再実行してください。" -ForegroundColor Yellow
    exit 0
}

Write-Host "1. RustDesk-JPN サーバー群 (hbbs / hbbr / rustdesk-api / Caddy) を起動中..." -ForegroundColor Cyan
docker compose --env-file $EnvFile -f (Join-Path $DeployDir "docker-compose.jpn-server.yml") up -d

# 公開鍵の生成待機
$PubKeyPath = Join-Path $DeployDir "data\id_ed25519.pub"
for ($i = 0; $i -lt 15; $i++) {
    if (Test-Path $PubKeyPath) { break }
    Start-Sleep -Seconds 1
}

if (-not (Test-Path $PubKeyPath)) {
    Write-Error "公開鍵 (data/id_ed25519.pub) がまだ生成されていません。docker logs rustdesk-jpn-hbbs を確認してください。"
}
$PubKey = (Get-Content $PubKeyPath -Raw).Trim()

# Tailscale Funnel が利用可能ならポート 8080 を自動 HTTPS (443) 公開
if (Get-Command tailscale -ErrorAction SilentlyContinue) {
    Write-Host "2. Tailscale Funnel で HTTPS (443 -> localhost:8080) をバックグラウンド公開中..." -ForegroundColor Cyan
    tailscale funnel --bg 8080
} else {
    Write-Host "2. [情報] tailscale コマンドが見つかりません。Cloudflare Tunnel またはルーター転送をご利用の場合はそのまま続行できます。" -ForegroundColor Gray
}

# .env から PUBLIC_DOMAIN を読み取り、配布用の rustdesk-jpn.json を自動出力
$DomainLine = Get-Content $EnvFile | Where-Object { $_ -match "^PUBLIC_DOMAIN=(.+)$" } | Select-Object -First 1
$Domain = if ($DomainLine -match "^PUBLIC_DOMAIN=(.+)$") { $Matches[1].Trim() } else { "localhost" }

$ClientJson = [ordered]@{
    app_name      = "RustDesk JPN"
    id_server     = $Domain
    relay_server  = $Domain
    api_server    = "https://$Domain"
    key           = $PubKey
    lock_server   = $true
    use_websocket = $true
    classic_ui    = $false
} | ConvertTo-Json -Depth 2

$OutJsonPath = Join-Path $DeployDir "rustdesk-jpn.json"
Set-Content -Path $OutJsonPath -Value $ClientJson -Encoding UTF8

Write-Host ""
Write-Host "=== セットアップ完了！ ===" -ForegroundColor Green
Write-Host "Google Cloud Console の承認済みリダイレクト URI:" -ForegroundColor White
Write-Host "  https://$Domain/api/oidc/callback" -ForegroundColor Yellow
Write-Host ""
Write-Host "クライアント配布用設定ファイルを生成しました:" -ForegroundColor White
Write-Host "  $OutJsonPath" -ForegroundColor Yellow
Write-Host "この rustdesk-jpn.json を rustdesk.exe と同じフォルダに置くだけで、全端末で設定ゼロ＆Googleログインが動作します！" -ForegroundColor Green
