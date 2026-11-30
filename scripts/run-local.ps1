# 本地手动跑一轮（等价于 Actions 里那一步），用于改配置后先验证再提交
# 用法： pwsh -File scripts\run-local.ps1
#        pwsh -File scripts\run-local.ps1 -NoPush      # 只看报告不推微信

param(
    [switch]$NoPush
)

$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

$env:TZ = "Asia/Shanghai"
$env:PYTHONUTF8 = "1"
$env:PYTHONIOENCODING = "utf-8"
$env:LITELLM_LOCAL_MODEL_COST_MAP = "True"
# 让程序按 CI 环境处理：不弹浏览器、不走本地代理
$env:GITHUB_ACTIONS = "true"

# 加载本地 secrets.env（如果没有，就只生成报告不推送）
if (Test-Path "secrets.env") {
    foreach ($line in Get-Content "secrets.env" -Encoding utf8) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith("#")) { continue }
        $i = $t.IndexOf("=")
        if ($i -lt 1) { continue }
        $k = $t.Substring(0, $i).Trim()
        $v = $t.Substring($i + 1).Trim().Trim('"').Trim("'")
        if ($v) { Set-Item -Path "env:$k" -Value $v }
    }
}

if ($NoPush) { $env:ENABLE_NOTIFICATION = "false" }

if (-not (Test-Path ".venv\Scripts\python.exe")) {
    throw "缺 .venv，先执行： uv sync"
}

& ".\.venv\Scripts\python.exe" -m trendradar
$code = $LASTEXITCODE

Write-Host "`n报告位置： output\index.html" -ForegroundColor Cyan
exit $code
