#!/usr/bin/env bash
# switch-review.sh: examine the latest nrs switch on nebula (read-only).
#
#   switch-review.sh            find the pane in this herdr workspace that ran nrs
#   switch-review.sh t2bj       read that herdr terminal
#   switch-review.sh --no-pane  skip the pane; journal and closure only
#
# Prints the pane's nrs output, what changed between the last two system
# generations, whether a reboot is needed, and the journal for the switch,
# read by cursor (never --since/--until; see SKILL.md).
set -euo pipefail

RED=$'\e[31m'
GREEN=$'\e[32m'
YELLOW=$'\e[33m'
BLUE=$'\e[34m'
NC=$'\e[0m'
if [[ ! -t 1 ]]; then RED='' GREEN='' YELLOW='' BLUE='' NC=''; fi

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

PANE=''
NO_PANE=0
for arg in "$@"; do
  case $arg in
    --no-pane) NO_PANE=1 ;;
    -h | --help) sed -n '2,11p' "$0"; exit 0 ;;
    -*) echo "unknown argument: $arg" >&2; exit 2 ;;
    *) PANE=$arg ;;
  esac
done

FINDINGS=0
section() { printf '\n%s== %s%s\n' "$BLUE" "$1" "$NC"; }
ok() { printf '%s  ok%s %s\n' "$GREEN" "$NC" "$1"; }
flag() { printf '%s  !  %s%s\n' "$RED" "$1" "$NC"; FINDINGS=$((FINDINGS + 1)); }
note() { printf '%s  ~  %s%s\n' "$YELLOW" "$1" "$NC"; }
indent() { sed 's/^/     /'; }
strip_ansi() { sed 's/\x1b\[[0-9;]*[A-Za-z]//g'; }
names() { nix-store -qR "$1" | sed 's|^/nix/store/[a-z0-9]\{32\}-||' | sort -u; }

grep -v -E '^[[:space:]]*(#|$)' "$HERE/journal-noise.patterns" >"$TMP/noise"

# ------------------------------------------------------------------- the pane
if ((!NO_PANE)) && command -v hc >/dev/null; then
  section "nrs output (herdr pane)"
  if [[ -z $PANE && -n ${HC_TERMINAL_ID:-} ]]; then
    hc ls --json >"$TMP/hc.json"
    ws=$(jq -r --arg me "$HC_TERMINAL_ID" '.terminals[] | select(.address == $me) | .where // ""' "$TMP/hc.json")
    ws=${ws%% / *}
    # Same workspace ("where" is "workspace / tab"), local (no machine/ prefix), not this terminal.
    mapfile -t candidates < <(jq -r --arg me "$HC_TERMINAL_ID" --arg ws "$ws" \
      '.terminals[] | select(.address != $me and (.address | contains("/") | not) and ((.where // "") | startswith($ws + " / "))) | .address' "$TMP/hc.json")
    for t in "${candidates[@]}"; do
      if hc read "$t" 2>/dev/null | grep -q -E '── timings ──|switching to system configuration|── state ──'; then
        PANE=$t
        break
      fi
    done
  fi
  if [[ -z $PANE ]]; then
    note "no pane in this workspace still shows nrs output (another program may have taken the screen, e.g. lazygit). Pass a terminal from hc ls, or rely on the journal below: it has the whole switch"
  else
    printf '     terminal %s\n' "$PANE"
    hc read "$PANE" 2>/dev/null | strip_ansi | sed '/^[[:space:]]*$/d' |
      sed -n '/changes:\|<<< \|── state ──\|authenticating\|activating:/,$p' | tail -n 45 | indent || true
    note "hc read holds only the screen and a little scrollback; the journal below has the full switch"
  fi
fi

# ---------------------------------------------------------------- generations
section "closure: last two system generations"
mapfile -t gens < <(ls -1d /nix/var/nix/profiles/system-*-link | sort -V | tail -n 2)
prev=${gens[0]} cur=${gens[1]}
pg=${prev##*/system-} cg=${cur##*/system-}
printf '     gen %s → gen %s (profile now: %s)\n' "${pg%-link}" "${cg%-link}" "$(readlink /nix/var/nix/profiles/system)"
names "$prev" >"$TMP/prev"
names "$cur" >"$TMP/cur"
comm -23 "$TMP/prev" "$TMP/cur" >"$TMP/removed"
comm -13 "$TMP/prev" "$TMP/cur" >"$TMP/added"
printf '     %d path name(s) gone, %d new (same-name paths with new hashes are not listed)\n' \
  "$(wc -l <"$TMP/removed")" "$(wc -l <"$TMP/added")"
head -n 25 "$TMP/removed" | sed 's/^/- /' | indent
head -n 25 "$TMP/added" | sed 's/^/+ /' | indent
# Hash-only changes (e.g. etc-fstab) show as identical names, so count them separately.
changed=$(comm -3 <(nix-store -qR "$prev" | sort) <(nix-store -qR "$cur" | sort) |
  sed 's|^[[:space:]]*/nix/store/[a-z0-9]\{32\}-||' | sort | uniq -d)
if [[ -n $changed ]]; then
  note "same name, new hash: $(tr '\n' ' ' <<<"$changed")"
fi

# --------------------------------------------------------------------- reboot
section "reboot needed?"
need=0
for f in kernel initrd kernel-modules; do
  if [[ $(readlink -f "/run/booted-system/$f") != $(readlink -f "/run/current-system/$f") ]]; then
    flag "$f differs from the booted system: reboot to run it"
    need=1
  fi
done
glibc() { nix-store -qR "$1" | grep -E -- '-glibc-[0-9][^/]*$' | sort -u; }
if [[ $(glibc /run/booted-system) != $(glibc /run/current-system) ]]; then
  flag "glibc changed since boot: reboot before logging out, or ly's PAM rejects the password"
  need=1
fi
if ((!need)); then ok "kernel, initrd, modules and glibc match the booted system: no reboot needed"; fi

# ----------------------------------------------------------- journal (cursor)
section "journal for the latest switch"
cursor=$({ journalctl -b -t nixos -g '^switching to system configuration' -n 1 --show-cursor -q --no-pager || true; } |
  sed -n 's/^-- cursor: //p')
if [[ -z $cursor ]]; then
  note "no switch this boot"
else
  { journalctl --cursor="$cursor" -o json --no-pager || true; } |
    jq -r '[.PRIORITY // "6",
            (.__REALTIME_TIMESTAMP | tonumber / 1000000 | floor | localtime | strftime("%H:%M:%S")),
            (.SYSLOG_IDENTIFIER // "?"),
            (.MESSAGE | if type == "string" then . else "<binary>" end)] | @tsv' 2>/dev/null |
    awk -F '\t' '{print} done && ++after >= 5 {exit}
                 /finished switching to system configuration|switching to system configuration .* failed/ {done = 1}' \
      >"$TMP/window" || true
  first=$(head -n 1 "$TMP/window" | cut -f2)
  last=$(tail -n 1 "$TMP/window" | cut -f2)
  printf '     %s → %s, %d journal lines\n' "$first" "$last" "$(wc -l <"$TMP/window")"
  if grep -q -P '\tswitching to system configuration .* failed \(status' "$TMP/window"; then
    status=$(grep -o -P 'failed \(status \K[0-9]+' "$TMP/window" | tail -n 1)
    flag "switch failed (status $status). 4 = a unit failed: the system is live, but the profile and boot entry stay old. Usually the machined.socket race; re-run nrs"
  else
    ok "switch finished"
  fi
  awk -F '\t' '$1 <= 4 {print $3": "$4}' "$TMP/window" | grep -v -E -f "$TMP/noise" >"$TMP/warn" || true
  if [[ -s $TMP/warn ]]; then
    flag "$(wc -l <"$TMP/warn") warning(s) during the switch:"
    cut -c1-220 "$TMP/warn" | indent
  else
    ok "no warnings during the switch (beyond known noise)"
  fi
  printf '     unit actions:\n'
  cut -f3- "$TMP/window" | grep -E '^switch-to-configuration\s.*(following|restarting|reloading|starting|stopping)' |
    cut -f2 | cut -c1-220 | indent || true
  note "\"new units were started\" = inactive on-demand units that the switch pulled back up (libvirtd idles out after 120 s; the NM dispatcher is D-Bus activated). An fstab change restarts local-fs/remote-fs targets and does this. Harmless"
fi

# ----------------------------------------------------------------- nrs status
if command -v nrs >/dev/null; then
  section "nrs --status"
  if nrs --status >"$TMP/nrs" 2>&1; then ok "consistent"; else flag "nrs --status needs attention"; fi
  strip_ansi <"$TMP/nrs" | sed -n '/── state ──/,$p' | indent
fi

section "summary"
if ((FINDINGS > 0)); then
  printf '%s  %d finding(s).%s\n' "$RED" "$FINDINGS" "$NC"
  exit 1
fi
ok "the switch looks clean"
