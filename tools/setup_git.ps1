$ErrorActionPreference = "Stop"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
Push-Location $repoRoot
try {
    git config core.hooksPath .githooks
    git config commit.template .gitmessage
    Write-Host "[OK] 已启用团队 Git 本地规范钩子 (.githooks) 与提交模板 (.gitmessage)。" -ForegroundColor Green
    Write-Host "     - 禁止直接在 main / develop 上直接提交散碎代码"
    Write-Host "     - 自动校验 Commit Message (feat: / fix: / docs: / refactor: / chore: ...)"
} finally {
    Pop-Location
}
