#!/usr/bin/env bash
set -euo pipefail

input=$(cat)
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

cwd=$(echo "$input" | jq -r '.cwd // .workspace.current_dir // ""')
model=$(echo "$input" | jq -r '.model.display_name // ""')
effort=$(echo "$input" | jq -r '.effort.level // empty')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')

# Model: drop the display name's trailing parenthetical — it states the context
# window size ("Opus 5 (1M context)"), which the context bar already covers in
# the form that actually changes. Put the reasoning effort in that slot instead.
model=${model%% (*}
[ -n "$effort" ] && model="$model ($effort)"

# Directory: show basename like starship default
dir=$(basename "$cwd")

# Git branch (skip optional locks)
branch=""
if git_branch=$(GIT_OPTIONAL_LOCKS=0 git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null); then
  branch=" $git_branch"
fi

# Context usage — dotbar braille bar of *used* context (green→red as it fills),
# with dotbar's own dim NN% suffix. Falls back to plain text without dotbar.
ctx_info=""
if [ -n "$remaining" ]; then
  used=$((100 - ${remaining%.*}))
  if command -v dotbar >/dev/null 2>&1; then
    ctx_info=" $(dotbar --dense "$used")"
  else
    ctx_info=" ctx:${used}%"
  fi
fi

# Profile badge — dynamically resolved from the active Claude config dir.
# The `claude` wrapper exports CLAUDE_CONFIG_DIR=~/.claude-<profile> (me|work).
profile_dir=$(basename "${CLAUDE_CONFIG_DIR:-$HOME/.claude}")
case "$profile_dir" in
  .claude-*) profile="${profile_dir#.claude-}" ;;
  .claude)   profile="default" ;;
  *)         profile="$profile_dir" ;;
esac

# OpenRouter: the `claude` wrapper runs the work profile through it, so the
# base URL, not the config dir, tells the two apart.
openrouter=""
if [ "${ANTHROPIC_BASE_URL:-}" = "https://openrouter.ai/api" ] || [ "$profile" = "openrouter" ]; then
  openrouter=1
fi

# Credit spend — $used/$budget plus a dense dotbar of the percentage. Anthropic
# login only; an OpenRouter run skips it.
#
# Unlike the personal profile, the work profile's statusline JSON carries no
# rate_limits block, so the numbers come from the OAuth usage endpoint that
# backs Claude Code's /usage panel (see claude-usage-work.ts). That's a
# network call against a per-account quota, so it never runs inline: read
# whatever the cache holds, and kick off a detached refresh only once the
# cache says the next attempt is due. Stale numbers beat a stalled statusline.
USAGE_CACHE=/tmp/claude-usage-work.json

spend_info=""
spend_pct=""
if [ -z "$openrouter" ] && [ "$profile" = "work" ]; then
  now=$(date +%s)
  cache=$(cat "$USAGE_CACHE" 2>/dev/null || echo '{}')
  read -r nextat spend_pct spend_used spend_limit <<<"$(
    echo "$cache" | jq -r '[((.nextAt//0)/1000|floor),
                            (.pct//""), (.used//""), (.limit//"")] | @tsv' 2>/dev/null
  )" || true
  nextat=${nextat:-0}
  if [ "$now" -ge "$nextat" ] && command -v bun >/dev/null 2>&1; then
    (nohup bun "$here/claude-usage-work.ts" >/dev/null 2>&1 &) || true
  fi
  if [ -n "$spend_pct" ]; then
    if command -v dotbar >/dev/null 2>&1; then
      spend_info=$(printf '  \033[2m%s/%s\033[0m %s' "$spend_used" "$spend_limit" "$(dotbar --dense "$spend_pct")")
    else
      spend_info=$(printf '  \033[2m%s/%s %s%%\033[0m' "$spend_used" "$spend_limit" "$spend_pct")
    fi
  fi
fi

# Badge. OpenRouter on Ghostty/Kitty: its icon (image id 199) through Kitty
# graphics Unicode placeholders, then a lime label. Otherwise a boxed label:
# bold near-black text on a filled truecolor background, padded.
#
# Ghostty/libghostty-vt keeps Kitty image storage per Screen (primary vs
# alternate). With `tui: "fullscreen"`, Claude switches to the alternate screen
# after launch, so any image uploaded by the wrapper on the primary screen is
# gone. Upload i=199 once per Claude process directly to Claude's TTY while the
# alternate screen is active (statusline children have no /dev/tty of their own).
OR_ICON_ID=199
OR_ICON_B64='iVBORw0KGgoAAAANSUhEUgAAACwAAAAiAgMAAABZ4NPiAAAADFBMVEUAAADP+E/P+E/P+E83Iug/AAAAA3RSTlMAVaoLuSc5AAAAnUlEQVR42o1QsQ3DMAyjvWTIkAM69BX/0WPij3pCekJO8NAlW0cvFRvJhtWt5UQQJCUJ/yFsJClJ+ZWG55DJN4CJHW4hM7DyuFHxADYBLLIjsHbfjsjS8wWTZmLTZyYgtOysvRbOWIyvJBMW6VzgvMI9BSN72Jqt85THrNM+dtCKsVvWmCQbW+C31K8bxYo6sv/EAhc2vLT17vpPfAB0tbRofRDRYQAAAABJRU5ErkJggg=='
if [ -n "$openrouter" ] && { [ "${TERM_PROGRAM:-}" = "ghostty" ] || [ -n "${KITTY_WINDOW_ID:-}" ]; }; then
  if [ -z "${CLAUDE_PID:-}" ] || [ ! -e "/tmp/claude-or-icon-${CLAUDE_PID}" ]; then
    or_pid="${CLAUDE_PID:-$PPID}"
    or_tty=""
    for _ in 1 2 3 4; do
      [ -n "$or_pid" ] && [ "$or_pid" -gt 1 ] 2>/dev/null || break
      read -r or_t or_ppid <<<"$(ps -o tty=,ppid= -p "$or_pid" 2>/dev/null || true)"
      if [ -n "${or_t:-}" ] && [ "$or_t" != "?" ] && [ "$or_t" != "??" ]; then
        or_tty="$or_t"
        break
      fi
      or_pid="${or_ppid:-}"
    done
    or_stamp="/tmp/claude-or-icon-${or_pid:-$PPID}"
    if [ -n "$or_tty" ] && [ ! -e "$or_stamp" ] && [ -w "/dev/$or_tty" ]; then
      { printf '\033_Ga=T,U=1,f=100,i=%d,c=2,r=1,q=2;%s\033\\' "$OR_ICON_ID" "$OR_ICON_B64" > "/dev/$or_tty" \
        && : > "$or_stamp"; } 2>/dev/null || true
    fi
  fi
  # 2-cell Unicode placeholder: fg RGB(0,0,199) = image id 199;
  # U+10EEEE (\364\216\273\256) + row0 U+0305 (\314\205) + col0 U+0305 / col1 U+030D (\314\215)
  icon=$(printf '\033[38;2;0;0;%dm\364\216\273\256\314\205\314\205\364\216\273\256\314\205\314\215\033[39m' "$OR_ICON_ID")
  badge=$(printf '%s \033[1;38;2;207;248;79mOPENROUTER\033[0m' "$icon")
else
  badge_name=$profile
  [ -n "$openrouter" ] && badge_name=openrouter
  case "$badge_name" in
    openrouter) badge_bg="207;248;79"  ;;   # OpenRouter lime
    work)       badge_bg="254;128;25"  ;;   # amber
    me)         badge_bg="131;165;152" ;;   # teal
    *)          badge_bg="146;131;116" ;;   # grey fallback
  esac
  label=$(printf '%s' "$badge_name" | tr '[:lower:]' '[:upper:]')
  badge=$(printf '\033[1;38;2;29;32;33;48;2;%sm %s \033[0m' "$badge_bg" "$label")
fi

# Trailing dim dot after the badge: Claude Code's renderer pads the statusline
# row to full width by extending the LAST styled span, so a line ending in a
# background-colored badge bleeds that background across the padding (trailing
# whitespace, even NBSP, gets trimmed first). End on a visible default-bg span.
printf '\033[34m%s\033[0m\033[32m%s\033[0m\033[33m%s\033[0m%s  \033[2m%s\033[0m   %s\033[0m \033[2m·\033[0m' \
  "$dir" "$branch" "$ctx_info" "$spend_info" "$model" "$badge"
