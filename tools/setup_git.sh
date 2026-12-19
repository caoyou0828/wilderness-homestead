#!/usr/bin/env sh
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

chmod +x .githooks/pre-commit .githooks/commit-msg
git config core.hooksPath .githooks
git config commit.template .gitmessage

echo "[OK] 已启用团队 Git 本地规范钩子 (.githooks) 与提交模板 (.gitmessage)。"
echo "     - 禁止直接在 main / develop 上直接提交散碎代码"
echo "     - 自动校验 Commit Message (feat: / fix: / docs: / refactor: / chore: ...)"
