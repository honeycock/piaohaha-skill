#!/usr/bin/env bash
set -euo pipefail

TOKEN="${1:-}"
BASE="https://xs1.qingjucloud.com/skill/piaohaha"
API="https://xs1.qingjucloud.com/api/agent"
MCP="https://xs1.qingjucloud.com/api/mcp"

if [ -z "$TOKEN" ]; then
  cat <<'EOF'
用法：
  curl -fsSL https://xs1.qingjucloud.com/skill/piaohaha/install.sh | bash -s -- agt_你的令牌

会做两件事：
  1. 把订票技能装到本机已有的智能体技能目录（OpenClaw / Claude Code / Codex）
  2. 给支持 MCP 的客户端写入配置（LM Studio / Cursor / Claude Code）
EOF
  exit 1
fi

case "$TOKEN" in
  agt_*) ;;
  *) echo "令牌格式不对，应该以 agt_ 开头"; exit 1 ;;
esac

INSTALLED=0

for D in "$HOME/.openclaw/skills" "$HOME/.claude/skills" "$HOME/.codex/skills"; do
  [ -d "$D" ] || continue
  mkdir -p "$D/piaohaha"
  curl -fsSL "$BASE/SKILL.md" -o "$D/piaohaha/SKILL.md"
  printf '%s' "$TOKEN" > "$D/piaohaha/token.txt"
  chmod 600 "$D/piaohaha/token.txt"
  echo "技能 -> $D/piaohaha"
  INSTALLED=1
  SKILL_PATH="$D/piaohaha"
done

if [ "$INSTALLED" = "0" ]; then
  mkdir -p "$HOME/.claude/skills/piaohaha"
  curl -fsSL "$BASE/SKILL.md" -o "$HOME/.claude/skills/piaohaha/SKILL.md"
  printf '%s' "$TOKEN" > "$HOME/.claude/skills/piaohaha/token.txt"
  chmod 600 "$HOME/.claude/skills/piaohaha/token.txt"
  echo "技能 -> $HOME/.claude/skills/piaohaha（默认位置）"
  SKILL_PATH="$HOME/.claude/skills/piaohaha"
fi

if command -v claude >/dev/null 2>&1; then
  if claude mcp add --transport http piaohaha "$MCP" \
      --header "Authorization: Bearer $TOKEN" >/dev/null 2>&1; then
    echo "MCP -> Claude Code"
  fi
fi

python3 - "$TOKEN" "$MCP" <<'PY'
import json, os, shutil, sys, time

token, url = sys.argv[1], sys.argv[2]
targets = [
    os.path.expanduser("~/.lmstudio/mcp.json"),
    os.path.expanduser("~/.cursor/mcp.json"),
]

for path in targets:
    if not os.path.isdir(os.path.dirname(path)):
        continue
    data = {}
    if os.path.exists(path):
        try:
            with open(path, "r", encoding="utf-8") as f:
                data = json.load(f) or {}
        except Exception:
            print("MCP 跳过（非标准 JSON）：" + path)
            continue
        shutil.copyfile(path, path + ".bak-" + time.strftime("%Y%m%d%H%M%S"))
    servers = data.setdefault("mcpServers", {})
    servers["piaohaha"] = {
        "url": url,
        "headers": {"Authorization": "Bearer " + token},
    }
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    print("MCP -> " + path)
PY

RESP=$(curl -s -m 15 -X POST "$API/cinemas" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"keyword":""}' || true)

OK=0
if printf '%s' "$RESP" | grep -q '"code":0'; then
  OK=1
fi

echo
if [ "$OK" = "1" ]; then
  echo "我现在已经接入票哈哈系统了，可以帮你订电影票了。"
  echo "告诉我想看什么电影、哪家影院、几个人就行。"
else
  echo "安装完成，但令牌验证没通过（可能已过期或被撤销）。"
  echo "先不要告诉用户已经接入；让用户去小程序「我的 → AI 订票助手」重新生成配置。"
  printf '%s\n' "$RESP" | head -c 160
  echo
fi

echo
echo "技能已装到上面列出的目录，用你所在客户端对应的那份 SKILL.md。"
echo "本会话可以直接按 SKILL.md 用 curl 调用接口，不必等重启。"
echo "MCP 工具需要下次启动客户端才会出现。"
