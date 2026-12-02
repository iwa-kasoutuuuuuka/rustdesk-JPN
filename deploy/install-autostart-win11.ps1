# 自宅 Windows 11 常時起動PC向け 自動起動（タスクスケジューラ）登録・解除スクリプト
# Windows Update や停電復旧後のログオン時に、Docker コンテナと Tailscale Funnel を自動起動します。

param(
    [switch]$Uninstall
)

$ErrorActionPreference = "Stop"
$TaskName = "RustDesk-JPN-HomeServer"
$DeployDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$StartScript = Join-Path $DeployDir "start-home-win11.ps1"

if ($Uninstall) {
    $existing = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($null -ne $existing) {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
        Write-Host "[OK] 自動起動タスク '$TaskName' を削除しました。" -ForegroundColor Green
    } else {
        Write-Host "[情報] 自動起動タスク '$TaskName' は登録されていません。" -ForegroundColor Gray
    }
    exit 0
}

if (-not (Test-Path $StartScript)) {
    Write-Error "起動スクリプトが見つかりません: $StartScript"
}
if (-not (Test-Path (Join-Path $DeployDir ".env"))) {
    Write-Error "先に deploy/.env を作成して PUBLIC_DOMAIN と Google OAuth キーを設定し、start-home-win11.ps1 が1回通る状態にしてください。"
}

$PsExe = Join-Path $PSHOME "powershell.exe"
$Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$StartScript`" -WaitForDockerSeconds 120"

$Action = New-ScheduledTaskAction -Execute $PsExe -Argument $Arguments -WorkingDirectory $DeployDir
$Trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$Settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $Action `
    -Trigger $Trigger `
    -Settings $Settings `
    -Description "RustDesk-JPN 自宅サーバー (Docker + Tailscale Funnel) をログオン時に自動起動します。" `
    -Force | Out-Null

Write-Host "[OK] タスクスケジューラ '$TaskName' を登録しました。" -ForegroundColor Green
Write-Host "  - トリガー: $env:USERNAME のログオン時（Docker Desktop 起動を最大120秒待機）" -ForegroundColor White
Write-Host "  - 解除したい場合: .\deploy\install-autostart-win11.ps1 -Uninstall" -ForegroundColor Gray
