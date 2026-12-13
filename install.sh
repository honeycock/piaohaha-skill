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
done

if [ "$INSTALLED" = "0" ]; then
  mkdir -p "$HOME/.claude/skills/piaohaha"
  curl -fsSL "$BASE/SKILL.md" -o "$HOME/.claude/skills/piaohaha/SKILL.md"
  printf '%s' "$TOKEN" > "$HOME/.claude/skills/piaohaha/token.txt"
  chmod 600 "$HOME/.claude/skills/piaohaha/token.txt"
  echo "技能 -> $HOME/.claude/skills/piaohaha（默认位置）"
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

if printf '%s' "$RESP" | grep -q '"code":0'; then
  echo "令牌验证通过。"
else
  echo "令牌验证没通过（可能已过期或被撤销）。"
  printf '%s\n' "$RESP" | head -c 160
  echo
fi

echo
echo "下一步：重启对应客户端，然后说「响水明天下午有什么电影」。"
echo "OpenClaw 没有 MCP 配置，用技能即可；它跑 curl 就能查。"
