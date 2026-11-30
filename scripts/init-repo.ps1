# 初始化仓库并推送到 GitHub
# 用法： pwsh -File scripts\init-repo.ps1 -RepoName trendradar [-Private] [-Proxy http://127.0.0.1:7890]

param(
    [string]$RepoName = "trendradar",
    [switch]$Private,
    [string]$Proxy = "http://127.0.0.1:7890"
)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw "缺 gh：先装 GitHub CLI" }
gh auth status 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw "gh 未登录：先执行 gh auth login" }

$owner = (gh api user --jq .login)
Write-Host "GitHub 账号： $owner" -ForegroundColor Cyan

# 走代理（本机直连 github.com 会超时）
if ($Proxy) {
    $env:HTTPS_PROXY = $Proxy
    $env:HTTP_PROXY = $Proxy
}

if (-not (Test-Path ".git")) {
    git init -b main | Out-Null
    Write-Host "已 git init (main)"
}

if (-not (git config --local user.name)) {
    git config --local user.name $owner
    git config --local user.email "$owner@users.noreply.github.com"
}
if ($Proxy) { git config --local http.proxy $Proxy }

git add -A
$staged = (git diff --cached --name-only | Measure-Object -Line).Lines
if ($staged -eq 0) { throw "没有可提交的改动" }

if (-not (git log -1 2>$null)) {
    git commit -m "chore: TrendRadar Actions deployment (config tuned + workflow rewritten)" | Out-Null
    Write-Host "首次提交： $staged 个文件"
} else {
    git commit -m "chore: update config/workflow" | Out-Null
    Write-Host "增量提交： $staged 个文件"
}

$visibility = if ($Private) { "--private" } else { "--public" }
$exists = gh repo view "$owner/$RepoName" 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "仓库已存在，直接推送" -ForegroundColor Yellow
    git remote remove origin 2>$null | Out-Null
    git remote add origin "https://github.com/$owner/$RepoName.git"
    git push -u origin main
} else {
    gh repo create $RepoName $visibility --source=. --remote=origin --push `
        --description "TrendRadar: hot-topic digest to WeChat via GitHub Actions"
}

if ($LASTEXITCODE -ne 0) { throw "推送失败，检查代理或权限" }

Write-Host "`n完成： https://github.com/$owner/$RepoName" -ForegroundColor Green
Write-Host "下一步： pwsh -File scripts\setup-secrets.ps1" -ForegroundColor Cyan
