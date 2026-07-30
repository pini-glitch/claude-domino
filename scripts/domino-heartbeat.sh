#!/bin/zsh
# Domino heartbeat — hourly single-flight launcher for the domino skill.
# CONFIG — edit these four lines:
REPO="$HOME/dev/your-repo"
CLAUDE_BIN="$(command -v claude)"
MODEL="opus"                                # orchestrator model
PROMPT="Read .claude/skills/domino/SKILL.md and execute it exactly. You are a fresh domino orchestrator session."
# /CONFIG
set -u
OPS="$REPO/ops/domino"; LOG_DIR="$OPS/logs"; mkdir -p "$LOG_DIR"
LOG="$LOG_DIR/heartbeat-$(date +%Y%m%d-%H%M%S).log"
[ -f "$OPS/ENABLED" ] || { echo "kill switch absent — disabled" >> "$LOG"; exit 0; }
if [ -f "$OPS/RUNNING.json" ]; then
  PID=$(sed -n 's/.*"pid":[[:space:]]*\([0-9]*\).*/\1/p' "$OPS/RUNNING.json" | head -1)
  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then echo "active pid=$PID — skip" >> "$LOG"; exit 0; fi
  AGE=$(( $(date +%s) - $(stat -f %m "$OPS/RUNNING.json" 2>/dev/null || stat -c %Y "$OPS/RUNNING.json") ))
  if [ -z "$PID" ] && [ "$AGE" -lt 14400 ]; then echo "pid-less lock ${AGE}s old — assume active" >> "$LOG"; exit 0; fi
  echo "stale lock (pid=${PID:-none}, age=${AGE}s) — clearing" >> "$LOG"; rm -f "$OPS/RUNNING.json"
fi
cd "$REPO" || exit 1
printf '{"pid": %d, "startedAt": "%s"}\n' "$$" "$(date -u +%FT%TZ)" > "$OPS/RUNNING.json"
"$CLAUDE_BIN" -p "$PROMPT" --model "$MODEL" --permission-mode acceptEdits >> "$LOG" 2>&1
echo "orchestrator exited $?" >> "$LOG"
rm -f "$OPS/RUNNING.json"
find "$LOG_DIR" -name 'heartbeat-*.log' -mtime +14 -delete 2>/dev/null
exit 0
