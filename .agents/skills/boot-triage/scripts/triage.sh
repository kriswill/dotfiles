#!/usr/bin/env bash
# triage.sh: read-only health sweep of the current boot on nebula (NixOS).
#
#   triage.sh          every check that runs without root
#   triage.sh --root   also the root-only checks (ESP layout, NVMe SMART), under
#                      one `sudo -v` (herdr-askpass prompts the user once)
#
# "!" lines are findings, "~" lines are notes. Exits 1 when there are findings.
# Known-benign lines are filtered out by journal-noise.patterns and
# hyprland-noise.patterns next to this script. Edit those, not this file.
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

ROOT=0
for arg in "$@"; do
  case $arg in
    --root) ROOT=1 ;;
    -h | --help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

FINDINGS=0
section() { printf '\n%s== %s%s\n' "$BLUE" "$1" "$NC"; }
ok() { printf '%s  ok%s %s\n' "$GREEN" "$NC" "$1"; }
flag() { printf '%s  !  %s%s\n' "$RED" "$1" "$NC"; FINDINGS=$((FINDINGS + 1)); }
note() { printf '%s  ~  %s%s\n' "$YELLOW" "$1" "$NC"; }
indent() { sed 's/^/     /'; }
strip_ansi() { sed 's/\x1b\[[0-9;]*[A-Za-z]//g'; }
# Count matching journal lines. journalctl -g exits 1 on no match, and pipefail
# would turn that into a script exit.
jcount() { { journalctl "$@" -q -o cat --no-pager || true; } | wc -l; }

grep -v -E '^[[:space:]]*(#|$)' "$HERE/journal-noise.patterns" >"$TMP/noise"
grep -v -E '^[[:space:]]*(#|$)' "$HERE/hyprland-noise.patterns" >"$TMP/hypr-noise"

# review FILE NOISE LABEL [CAP]: show the lines the noise catalogue doesn't explain.
review() {
  local file=$1 noise=$2 label=$3 cap=${4:-40} total kept
  # Continuation lines of multi-line messages (coredump stack traces) start
  # with whitespace. Their first line is kept.
  grep -v -E '^[[:space:]]' "$file" >"$file.first" || true
  total=$(wc -l <"$file.first")
  grep -v -E -f "$noise" "$file.first" >"$file.kept" || true
  kept=$(wc -l <"$file.kept")
  if ((kept == 0)); then
    ok "$label: nothing beyond known noise ($total benign line(s) filtered)"
    return 0
  fi
  # Group repeats: drop the timestamp and host, then blank out PIDs and
  # numbers. Most frequent first, each with its first raw example.
  awk '{
      msg = $0; sub(/^\[ *[0-9.]+\] [^ ]+ /, "", msg)
      key = msg; gsub(/\[[0-9]+\]/, "[]", key); gsub(/[0-9]+/, "N", key)
      if (!(key in n)) { order[++k] = key; ex[key] = $0 }
      n[key]++
    }
    END { for (i = 1; i <= k; i++) printf "%d\t%s\n", n[order[i]], ex[order[i]] }' "$file.kept" |
    sort -t $'\t' -k1,1nr -s >"$file.groups"
  local groups
  groups=$(wc -l <"$file.groups")
  flag "$label: $kept line(s) in $groups group(s) not in the noise catalogue ($((total - kept)) benign filtered)"
  head -n "$cap" "$file.groups" | awk -F '\t' '{printf "%4dx  %s\n", $1, $2}' | cut -c1-230 | indent
  if ((groups > cap)); then note "…and $((groups - cap)) more group(s)"; fi
}

# ------------------------------------------------------------------------ boot
section "boot"
btime=$(awk '/^btime/{print $2}' /proc/stat)
now=$(date +%s)
printf '     booted %s, up %d min\n' "$(date -d "@$btime" '+%F %T %Z')" $(((now - btime) / 60))
boots=$(journalctl --list-boots -o json --no-pager)
prev_first=0 prev_last=0
if (($(jq length <<<"$boots") >= 2)); then
  prev_first=$(jq '.[-2].first_entry' <<<"$boots")
  prev_last=$(jq '.[-2].last_entry' <<<"$boots")
  cur_first=$(jq '.[-1].first_entry' <<<"$boots")
  gap=$(((cur_first - prev_last) / 1000000))
  printf '     previous boot %s → %s; %ds from its last log line to this boot'\''s first\n' \
    "$(date -d "@$((prev_first / 1000000))" '+%F %T')" "$(date -d "@$((prev_last / 1000000))" '+%F %T')" "$gap"
  if ((gap > 300)); then
    flag "the restart took ${gap}s (normally 2-3 min): firmware or POST stall? Debug code 44 with the DRAM LED lit = DDR5 retraining hang; a cold power cycle clears it"
  fi
  prev_tail=$(journalctl -b -1 -n 15 -o cat --no-pager -q || true)
  if grep -q -E 'Journal stopped|systemd-shutdown' <<<"$prev_tail"; then
    ok "previous boot shut down cleanly"
  else
    flag "previous boot has no clean-shutdown trail (crash, hang or power loss): read journalctl -b -1 -n 80"
  fi
fi
if command -v nrs >/dev/null; then
  if nrs --status >"$TMP/nrs" 2>&1; then
    ok "nrs --status: consistent"
  else
    flag "nrs --status needs attention:"
  fi
  strip_ansi <"$TMP/nrs" | grep -E '^\s+(booted|running|boot default)|✔|✘|⚠|!' | indent || true
fi

# ----------------------------------------------------------------------- units
section "units"
sys_failed=$(systemctl --failed --no-legend --plain --no-pager | awk '{print $1}')
usr_failed=$(systemctl --user --failed --no-legend --plain --no-pager | awk '{print $1}')
if [[ -z $sys_failed$usr_failed ]]; then
  ok "no failed system or user units"
else
  for u in $sys_failed; do flag "failed system unit: $u (systemctl status $u)"; done
  for u in $usr_failed; do flag "failed user unit: $u (systemctl --user status $u)"; done
fi
kills=$(jcount -b -u systemd-oomd -g 'Killed')
if ((kills > 0)); then flag "systemd-oomd killed $kills unit(s) this boot: journalctl -b -u systemd-oomd"; fi

# ------------------------------------------------------------------- coredumps
section "coredumps"
coredumpctl list --since "@$btime" --json=short --no-pager 2>/dev/null >"$TMP/cores" || true
if [[ -s $TMP/cores ]] && (($(jq length "$TMP/cores") > 0)); then
  flag "$(jq length "$TMP/cores") coredump(s) since boot (coredumpctl info <pid>):"
  jq -r '.[] | "\(.time / 1000000 | floor | localtime | strftime("%H:%M:%S"))  sig \(.sig)  pid \(.pid)  \(.exe)"' "$TMP/cores" | indent
else
  ok "no coredumps since boot"
fi

# --------------------------------------------------------------------- journal
section "journal (this boot, warning and above)"
journalctl -b -p warning -o short-monotonic --no-pager -q >"$TMP/sys" || true
review "$TMP/sys" "$TMP/noise" "system journal"
journalctl --user -b -p warning -o short-monotonic --no-pager -q >"$TMP/usr" || true
review "$TMP/usr" "$TMP/noise" "user journal"

# ---------------------------------------------------------------------- kernel
section "kernel: hardware and filesystem errors"
HW='mce: \[Hardware Error\]|Machine check|PCIe Bus Error|AER: (Corrected|Uncorrected|Multiple)|I/O error|nvme[0-9]+: .*(timeout|reset|I/O|failed)|EXT4-fs (error|warning)|EXT4-fs .*(corrupt|error count)|segfault at|general protection fault|Oops|BUG: |Call Trace|NVRM: Xid|NVRM: API mismatch|soft lockup|hung_task|blocked for more than|critical temperature|Out of memory|oom-kill'
journalctl -b -k -o short-monotonic --no-pager -q | grep -E "$HW" >"$TMP/hw" || true
if [[ -s $TMP/hw ]]; then
  flag "$(wc -l <"$TMP/hw") kernel error line(s):"
  head -n 30 "$TMP/hw" | cut -c1-220 | indent
else
  ok "none (MCE, AER, NVMe, ext4, oops, NVIDIA Xid/API mismatch, lockups, OOM)"
fi

# ----------------------------------------------------------------------- clock
section "clock"
if [[ -e /etc/adjtime ]]; then
  mode=$(sed -n 3p /etc/adjtime)
  if [[ $mode == LOCAL ]]; then
    flag "/etc/adjtime says LOCAL, so PID 1 shifts the clock at every boot. Fix: sudo rm /etc/adjtime (timedatectl set-local-rtc can't fix it: NixOS points timedated at /etc/static/adjtime)"
  else
    note "/etc/adjtime present ($mode); NixOS doesn't manage it while time.hardwareClockInLocalTime = false"
  fi
else
  ok "/etc/adjtime absent: the RTC is read as UTC"
fi
if [[ $(timedatectl show -p NTPSynchronized --value) == yes ]]; then
  ok "NTP synchronized"
else
  flag "NTP not synchronized (timedatectl timesync-status)"
fi
if [[ -r /sys/class/rtc/rtc0/since_epoch ]]; then
  drift=$(($(cat /sys/class/rtc/rtc0/since_epoch) - $(date +%s)))
  abs=${drift#-}
  if ((abs > 3600)); then
    flag "RTC is ${drift}s off UTC: it holds local time (Windows writes local time unless RealTimeIsUniversal=1)"
  elif ((abs > 10)); then
    note "RTC is ${drift}s off system time (the kernel's 11-minute sync corrects it)"
  else
    ok "RTC within ${abs}s of system time"
  fi
fi
warp=$(jcount -b -g 'RTC configured in localtime')
jumps=$(jcount -b -t systemd-journald -g 'Time jumped backwards')
if ((warp > 0)); then
  flag "PID 1 applied a localtime RTC shift this boot. Entries from that window carry wrong timestamps, so journalctl --since/--until is unreliable for this boot (use -b with grep, or a cursor)"
fi
if ((jumps > 0)); then
  note "journald saw the clock jump backwards $jumps time(s) this boot (a shift being undone, or NTP stepping a drifted RTC)"
fi

# ----------------------------------------------------------------- boot timing
section "boot timing"
systemd-analyze 2>&1 | head -n 1 | indent || true
note "firmware ~36s is DDR5 memory training (normal here). What gated graphical.target:"
# critical-chain, not blame: blame ranks background units (nixploit's ~50 s
# scan) that never held up the boot.
systemd-analyze critical-chain --no-pager graphical.target 2>/dev/null | sed -n '/^graphical.target/,$p' | head -n 8 | indent || true

# --------------------------------------------------------------- previous boot
if ((prev_last > 0)); then
  section "previous boot (-1)"
  journalctl -b -1 -p err -o short-monotonic --no-pager -q >"$TMP/prev" || true
  review "$TMP/prev" "$TMP/noise" "previous boot errors" 25
  { journalctl -b -1 -t nixos -o short-iso --no-pager -q || true; } | grep -E 'failed \(status' >"$TMP/switch-fail" || true
  while IFS= read -r line; do
    note "switch failed: ${line##*failed }. Status 4 = a unit failed, usually the machined.socket race on a systemd bump. Check that a later switch finished: journalctl -b -1 -t nixos"
  done <"$TMP/switch-fail"
  coredumpctl list --since "@$((prev_first / 1000000))" --until "@$((prev_last / 1000000))" \
    --json=short --no-pager 2>/dev/null >"$TMP/pcores" || true
  if [[ -s $TMP/pcores ]] && (($(jq length "$TMP/pcores") > 0)); then
    note "$(jq length "$TMP/pcores") coredump(s) during the previous boot; top executables:"
    jq -r 'group_by(.exe) | sort_by(-length)[:12][] | "\(length)x  sig \(.[0].sig)  last \(.[-1].time / 1000000 | floor | localtime | strftime("%m-%d %H:%M"))  \(.[0].exe)"' "$TMP/pcores" | indent
  fi
fi

# -------------------------------------------------------------------- hyprland
section "hyprland"
log=$(ls -t "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/hypr/*/hyprland.log 2>/dev/null | head -n 1 || true)
if [[ -z $log ]]; then
  note "no Hyprland log (not in a Hyprland session?)"
else
  grep -E '^(ERR|CRIT|WARN)' "$log" >"$TMP/hypr" || true
  review "$TMP/hypr" "$TMP/hypr-noise" "hyprland.log" 20
  config_errors=$(hyprctl configerrors 2>/dev/null || true)
  if [[ -n ${config_errors//[[:space:]]/} ]]; then
    flag "hyprctl configerrors:"
    printf '%s\n' "$config_errors" | indent
  else
    ok "no Hyprland config errors"
  fi
  monitors=$(hyprctl monitors 2>/dev/null || true)
  if grep -q 'currentFormat: XBGR2101010' <<<"$monitors"; then
    ok "10-bit output active (the XR30 → XB30 fallback worked)"
  fi
fi

# ------------------------------------------------------------------ root-only
section "root-only: ESP and NVMe health"
if ((ROOT)); then
  sudo -v
  # The redirect is meant to run as the user, into this script's own temp dir.
  # shellcheck disable=SC2024
  sudo sh -c '
    echo "ESP: $(ls -A /boot | tr "\n" " ")"
    [ -e /boot/loader ] && echo "STALE /boot/loader"
    for d in /boot/EFI/*; do [ "${d##*/}" = NixOS-boot ] || echo "EXTRA-EFI $d"; done
    echo "KERNELS $(ls /boot/kernels | wc -l)"
    for n in /dev/nvme[0-9]n1; do echo "SMART $n"; smartctl -H -A "$n"; done
  ' >"$TMP/root" 2>&1 || true
  grep '^ESP:' "$TMP/root" | indent || true
  if grep -q '^STALE /boot/loader' "$TMP/root"; then
    flag "/boot/loader exists: systemd-boot leftovers (GRUB is the loader). Check that grub.cfg doesn't reference them, then remove /boot/loader and /boot/EFI/nixos"
  else
    ok "no systemd-boot leftovers on the ESP"
  fi
  grep '^EXTRA-EFI' "$TMP/root" | sed 's/^EXTRA-EFI /unexpected EFI dir: /' | while IFS= read -r l; do note "$l"; done || true
  note "$(grep '^KERNELS' "$TMP/root" | sed 's/KERNELS/kernel+initrd files in \/boot\/kernels:/')"
  awk '/^SMART \/dev/{d=$2}
       /overall-health/{print d, "health", $NF}
       /Critical Warning/{print d, "critical", $NF}
       /Media and Data Integrity Errors/{print d, "media", $NF}
       /Percentage Used/{print d, "wear", $NF}' "$TMP/root" >"$TMP/smart" || true
  for dev in $(awk '{print $1}' "$TMP/smart" | sort -u); do
    health=$(awk -v d="$dev" '$1==d && $2=="health"{print $3}' "$TMP/smart")
    crit=$(awk -v d="$dev" '$1==d && $2=="critical"{print $3}' "$TMP/smart")
    media=$(awk -v d="$dev" '$1==d && $2=="media"{print $3}' "$TMP/smart")
    wear=$(awk -v d="$dev" '$1==d && $2=="wear"{print $3}' "$TMP/smart")
    if [[ $health == PASSED && $crit == 0x00 && $media == 0 ]]; then
      ok "$dev SMART passed, no media errors, wear $wear"
    else
      flag "$dev SMART: health=$health critical=$crit media_errors=$media wear=$wear (sudo smartctl -a $dev)"
    fi
  done
else
  note "skipped; rerun with --root (one password prompt via herdr-askpass)"
fi

# --------------------------------------------------------------------- summary
section "summary"
if ((FINDINGS > 0)); then
  printf '%s  %d finding(s).%s Investigate each "!" line; SKILL.md explains the known ones.\n' "$RED" "$FINDINGS" "$NC"
  exit 1
fi
ok "nothing beyond known noise"
