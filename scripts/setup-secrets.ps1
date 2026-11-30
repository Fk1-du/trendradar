# 一键把 secrets.env 里的值写进 GitHub 仓库 Secrets
# 用法：  pwsh -File scripts\setup-secrets.ps1 [-Repo owner/name]
# 依赖：  gh（已 gh auth login）

param(
    [string]$Repo = "",
    [string]$EnvFile = "secrets.env"
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "找不到 gh，请先安装 GitHub CLI 并登录：gh auth login"
}

if (-not (Test-Path $EnvFile)) {
    throw "找不到 $EnvFile，请先复制 secrets.env.example 为 secrets.env 并填好"
}

# 解析 KEY=VALUE（忽略空行与 # 注释，允许值里有 = 和空格）
$pairs = @{}
foreach ($line in Get-Content $EnvFile -Encoding utf8) {
    $t = $line.Trim()
    if (-not $t -or $t.StartsWith("#")) { continue }
    $i = $t.IndexOf("=")
    if ($i -lt 1) { continue }
    $k = $t.Substring(0, $i).Trim()
    $v = $t.Substring($i + 1).Trim().Trim('"').Trim("'")
    if ($v) { $pairs[$k] = $v }
}

if (-not $pairs.Count) { throw "$EnvFile 里没有解析到任何 KV" }

$target = if ($Repo) { "--repo $Repo" } else { "" }
Write-Host "将写入 $($pairs.Count) 个 Secret：" -ForegroundColor Cyan
$pairs.Keys | Sort-Object | ForEach-Object { "  - $_" }

foreach ($k in $pairs.Keys) {
    $v = $pairs[$k]
    # 用管道传值，避免密钥出现在进程命令行历史里
    $v | gh secret set $k $target
    if ($LASTEXITCODE -ne 0) { throw "写入 $k 失败" }
    Write-Host "  ✅ $k" -ForegroundColor Green
}

Write-Host "`n完成。核对： gh secret list $target" -ForegroundColor Cyan
