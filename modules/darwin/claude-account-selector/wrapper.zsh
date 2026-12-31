# ---------------------------------------------------------------------------
# claude — profile-aware wrapper around the Claude Code CLI
#   claude [me|work|or] [args…]  launch; me/work force the profile for this run
#                                (`or` is an alias for `work`)
#   claude                       launch; profile = longest-prefix match of $PWD
#   claude pin <me|work|or> [path]  remember path-prefix → profile (default: cwd)
#   claude unpin [path]          forget a pinned prefix (default: cwd)
#   claude which [path]          show which profile a path resolves to
#   claude pins                  list all rules (built-in + pinned)
# Built-in default: under ~/src/perforce → work; everything else → me.
# `work` runs through OpenRouter (key: /run/secrets/openrouter-api-key), not an
# Anthropic login; every other profile uses its OAuth login or keychain token.
# Pins: $XDG_STATE_HOME/claude/profile-map.tsv (mutable, NOT nix-managed).
# Bypass the wrapper entirely with:  command claude …
# NOTE: never name a local `path` here — it is zsh's special $PATH array.
# NOTE: launches also get _CCW_LAUNCH_FLAGS prepended (see below) — currently
#       --disallowedTools=Workflow, to keep that tool's ~7.9k-token definition out
#       of the context window. Pass your own --tools/--disallowedTools to override.
# ---------------------------------------------------------------------------

# Inputs — the nix module assigns these (as global shell variables) ahead of this
# file; the fallbacks keep the wrapper working standalone (e.g. under test):
#   _CCW_DEFAULT_PROFILE  scalar  profile used when no rule matches
#   _CCW_VALID_PROFILES   array   accepted profile names
#   _CCW_RULES            assoc   path-prefix -> profile (longest match wins)
: ${_CCW_DEFAULT_PROFILE:=me}
(( ${+_CCW_VALID_PROFILES} )) || _CCW_VALID_PROFILES=(me work)
(( ${+_CCW_RULES} ))          || typeset -gA _CCW_RULES=("$HOME/src/perforce" work)

_ccw_is_profile() { emulate -L zsh; [[ -n "$1" ]] && (( ${_CCW_VALID_PROFILES[(Ie)$1]} )); }  # exact array membership

# Emit the configured rules as TSV (prefix<TAB>profile), one per line.
_ccw_builtin_rules() { emulate -L zsh; local k; for k in "${(@k)_CCW_RULES}"; do printf '%s\t%s\n' "$k" "${_CCW_RULES[$k]}"; done; }
_ccw_map_file()      { printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/claude/profile-map.tsv"; }

_ccw_abspath() {                       # absolutize + normalize (default: cwd)
  emulate -L zsh
  local p="${1:-$PWD}"
  [[ "$p" != /* ]] && p="$PWD/$p"
  print -r -- "${p:A}"
}

_ccw_resolve() {                       # $1 = abs path → winning profile ("" if none)
  emulate -L zsh
  local target="$1" prefix profile best_len=-1 best=""
  local mapf; mapf="$(_ccw_map_file)"
  local data; data="$(_ccw_builtin_rules)"
  [[ -r "$mapf" ]] && data+=$'\n'"$(<"$mapf")"          # native read — no cat fork
  while IFS=$'\t' read -r prefix profile; do
    prefix="${prefix%$'\r'}"; profile="${profile%$'\r'}"   # tolerate CRLF-edited maps
    [[ -z "$prefix" || "$prefix" == \#* ]] && continue
    _ccw_is_profile "$profile" || continue                 # ignore rules with an unknown profile
    prefix="${prefix:A}"
    [[ "$target" == "$prefix" || "$target" == "$prefix"/* ]] || continue
    (( ${#prefix} >= best_len )) && { best_len=${#prefix}; best="$profile"; }   # user pins (read last) win ties
  done <<< "$data"
  print -r -- "$best"
}

_ccw_token() { security find-generic-password -s "claude-token-$1" -a "$USER" -w 2>/dev/null; }

# Flags prepended to every launch. Workflow's tool definition costs ~7.9k tokens of
# context on its own (measured 2026-08-17 against 2.1.234, as the marginal cost of
# adding it to an otherwise-full tool set) — the single most expensive tool by a wide
# margin — and nothing here uses multi-agent orchestration.
#
# The `=` form is REQUIRED. --disallowedTools is variadic, so the space form
# ("--disallowedTools Workflow") swallows a following positional argument: injected
# ahead of "$@", `claude "fix the build"` would parse the prompt as a second tool name
# and launch with no prompt at all. The `=` form takes exactly one value. Verified both
# ways against 2.1.234 — do not "tidy" this into a space.
typeset -ga _CCW_LAUNCH_FLAGS=(--disallowedTools=Workflow)

# Populate the global array _ccw_flags with the flags to inject, given the launch args.
# Emptied — inject nothing — in two cases:
#   1. the caller passed a tool-selection flag of their own, so an explicit
#      `claude --tools …` / `--disallowedTools …` wins outright instead of silently
#      competing with the injected copy (commander would keep only one);
#   2. an auth verb, which _ccw_exec_with_profile detects by inspecting $1 — a
#      prepended flag would shift that verb out of $1 and defeat the check, injecting
#      a token into the very flows that must not have one. Auth verbs start no
#      session, so they have no context window to economize anyway.
_ccw_launch_flags() {
  emulate -L zsh
  typeset -ga _ccw_flags=("${_CCW_LAUNCH_FLAGS[@]}")
  case "$1" in setup-token|login|auth) _ccw_flags=(); return ;; esac
  local a
  for a in "$@"; do
    case "${a%%=*}" in                      # ${a%%=*} folds --tools=x and --tools together
      --tools|--allowedTools|--allowed-tools|--disallowedTools|--disallowed-tools)
        _ccw_flags=(); return ;;
    esac
  done
}

# True if the profile config dir $1 already has a working interactive OAuth login
# (`authMethod "claude.ai"`). Blanks CLAUDE_CODE_OAUTH_TOKEN for the probe (empty is
# treated as unset) so it reflects the stored login, not any inherited/injected
# token. Patterns tolerate JSON whitespace. ~0.2s, offline (reads stored creds).
# stdin is detached (</dev/null) so the probe can never consume a launch's piped
# input — e.g. `echo … | claude -p` must reach the real CLI, not this probe.
_ccw_logged_in() {
  emulate -L zsh
  local out
  out="$(CLAUDE_CODE_OAUTH_TOKEN='' CLAUDE_CONFIG_DIR="$1" command claude auth status --json </dev/null 2>/dev/null)"
  [[ "$out" =~ '"loggedIn"[[:space:]]*:[[:space:]]*true' ]] && [[ "$out" =~ '"authMethod"[[:space:]]*:[[:space:]]*"claude\.ai"' ]]
}

# Remove the row whose first (tab-separated) field equals $2 from map file $1.
# Uses ENVIRON (not `awk -v`) so backslashes in the path aren't escape-processed.
_ccw_map_remove() {
  emulate -L zsh
  [[ -f "$1" ]] || return 0
  CCW_KEY="$2" awk -F'\t' '$1 != ENVIRON["CCW_KEY"]' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# Exec the real binary $1 through OpenRouter with config dir $2, passing the remaining
# args through. The key is read from the sops secret at call time, so a rotated key
# works without a new shell. The blank ANTHROPIC_API_KEY keeps an inherited key from
# competing with the bearer token.
_ccw_exec_openrouter() {
  emulate -L zsh
  local bin="$1" cfg="$2"; shift 2
  local key_file=/run/secrets/openrouter-api-key
  if [[ ! -r $key_file ]]; then
    print -u2 "claude work: $key_file not readable (programs.openrouter-api off on this host?)"
    return 1
  fi
  # Register the 44x34 OpenRouter icon once as Kitty graphics virtual placement
  # i=199 (2x1 cells, U=1 silent) for statusline-command.sh's U+10EEEE placeholders.
  if [[ -t 1 && ( ${TERM_PROGRAM:-} == ghostty || -n ${KITTY_WINDOW_ID:-} ) ]]; then
    local or_icon_b64='iVBORw0KGgoAAAANSUhEUgAAACwAAAAiAgMAAABZ4NPiAAAADFBMVEUAAADP+E/P+E/P+E83Iug/AAAAA3RSTlMAVaoLuSc5AAAAnUlEQVR42o1QsQ3DMAyjvWTIkAM69BX/0WPij3pCekJO8NAlW0cvFRvJhtWt5UQQJCUJ/yFsJClJ+ZWG55DJN4CJHW4hM7DyuFHxADYBLLIjsHbfjsjS8wWTZmLTZyYgtOysvRbOWIyvJBMW6VzgvMI9BSN72Jqt85THrNM+dtCKsVvWmCQbW+C31K8bxYo6sv/EAhc2vLT17vpPfAB0tbRofRDRYQAAAABJRU5ErkJggg=='
    printf '\033_Ga=T,U=1,f=100,i=199,c=2,r=1,q=2;%s\033\\' "$or_icon_b64"
  fi
  CLAUDE_CONFIG_DIR="$cfg" \
  ANTHROPIC_BASE_URL="https://openrouter.ai/api" \
  ANTHROPIC_AUTH_TOKEN="$(<$key_file)" \
  ANTHROPIC_API_KEY="" \
    command "$bin" "$@"
}

# Exec the real binary $1 under profile $2's config dir, passing the remaining args
# through. `work` goes to _ccw_exec_openrouter. For other profiles, the auth source, in
# order of preference:
#   1. an existing interactive OAuth login in the profile's config dir (modern Claude
#      Code isolates the login per CLAUDE_CONFIG_DIR — see README), used as-is; or
#   2. the profile's keychain token as a fallback, injected via CLAUDE_CODE_OAUTH_TOKEN.
# During auth flows (setup-token / login / `auth …`) no token is injected — it would
# shadow the flow. Factored out so claude() and ccglass() (which spawns the real
# claude binary directly, dodging the function) stay in lock-step; the prefer-login
# probe keys off `claude auth status`, so it's meaningful for ccglass too (its first
# arg is a provider, never an auth verb).
_ccw_exec_with_profile() {
  emulate -L zsh
  local bin="$1" profile="$2"; shift 2
  local cfg="$HOME/.claude-$profile" tok=""
  if [[ "$profile" == work ]]; then _ccw_exec_openrouter "$bin" "$cfg" "$@"; return; fi
  case "$1" in
    setup-token|login|auth) ;;                                  # auth flow → no token
    *) _ccw_logged_in "$cfg" || tok="$(_ccw_token "$profile")" ;;  # else prefer login, fall back to token
  esac
  if [[ -n "$tok" ]]; then
    CLAUDE_CONFIG_DIR="$cfg" CLAUDE_CODE_OAUTH_TOKEN="$tok" command "$bin" "$@"
  else
    CLAUDE_CONFIG_DIR="$cfg" command "$bin" "$@"
  fi
}

claude() {
  emulate -L zsh
  local mapf tgt profile verb="$1"

  case "$verb" in
    pin)
      shift; profile="$1"; shift
      [[ "$profile" == or ]] && profile=work
      _ccw_is_profile "$profile" || { print -u2 "claude pin: profile must be one of: ${_CCW_VALID_PROFILES[*]}"; return 2; }
      tgt="$(_ccw_abspath "$1")"
      [[ "$tgt" == *$'\t'* || "$tgt" == *$'\n'* ]] && { print -u2 "claude pin: path contains a tab/newline (unsupported)"; return 2; }
      mapf="$(_ccw_map_file)"; mkdir -p "${mapf:h}"
      _ccw_map_remove "$mapf" "$tgt"
      printf '%s\t%s\n' "$tgt" "$profile" >> "$mapf"
      print -r -- "pinned   $tgt → $profile"; return 0 ;;
    unpin)
      shift; tgt="$(_ccw_abspath "$1")"; mapf="$(_ccw_map_file)"
      [[ -f "$mapf" ]] || { print -r -- "no pins"; return 0; }
      if CCW_KEY="$tgt" awk -F'\t' '$1==ENVIRON["CCW_KEY"]{f=1} END{exit !f}' "$mapf"; then
        _ccw_map_remove "$mapf" "$tgt"
        print -r -- "unpinned $tgt"
      else print -r -- "no pin at $tgt"; fi
      return 0 ;;
    which)
      shift; tgt="$(_ccw_abspath "$1")"; profile="$(_ccw_resolve "$tgt")"; profile="${profile:-$_CCW_DEFAULT_PROFILE}"
      print -r -- "$tgt → $profile   (CLAUDE_CONFIG_DIR=$HOME/.claude-$profile)"; return 0 ;;
    pins)
      print -r -- "# built-in"; _ccw_builtin_rules
      mapf="$(_ccw_map_file)"; print -r -- "# pinned ($mapf)"; [[ -r "$mapf" ]] && cat "$mapf"
      return 0 ;;
  esac

  # launch
  # An explicit CLAUDE_CONFIG_DIR from the caller wins — pass through untouched, so
  # e.g. `CLAUDE_CONFIG_DIR=~/.claude-work claude setup-token` targets that dir.
  if [[ -n "$CLAUDE_CONFIG_DIR" ]]; then
    _ccw_launch_flags "$@"
    command claude "${_ccw_flags[@]}" "$@"; return
  fi
  case "$verb" in
    me)      profile="me"; shift ;;
    work|or) profile="work"; shift ;;
    *)       profile="$(_ccw_resolve "$(_ccw_abspath)")" ;;
  esac
  profile="${profile:-$_CCW_DEFAULT_PROFILE}"
  # the helper sets CLAUDE_CONFIG_DIR, then prefers the profile's interactive login
  # and falls back to the keychain token (skipping the token during auth flows).
  # _ccw_launch_flags runs after the me/work/or shift, so it sees the args the CLI will,
  # and leaves $1 alone for auth verbs so the helper's token check still fires.
  _ccw_launch_flags "$@"
  _ccw_exec_with_profile claude "$profile" "${_ccw_flags[@]}" "$@"
}

# ccglass — the LLM-traffic inspector (https://github.com/jianshuo/ccglass) starts
# a logging reverse-proxy and spawns the real `claude` binary directly via Node
# (no shell), so the claude() function above never runs for it and the child would
# otherwise land in the default ~/.claude scope. Resolve the profile here and
# export the same env; ccglass passes its environment straight through to the
# child, so claude lands in the right account and its traffic flows via the proxy.
#   ccglass [args…]   profile = longest-prefix match of $PWD (same rules as claude)
# An explicit CLAUDE_CONFIG_DIR from the caller wins — pass through untouched.
ccglass() {
  emulate -L zsh
  local profile
  if [[ -n "$CLAUDE_CONFIG_DIR" ]]; then command ccglass "$@"; return; fi
  profile="$(_ccw_resolve "$(_ccw_abspath)")"; profile="${profile:-$_CCW_DEFAULT_PROFILE}"
  _ccw_exec_with_profile ccglass "$profile" "$@"
}
