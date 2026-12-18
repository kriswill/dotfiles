#!/usr/bin/env bash
# Exercise the nix inside a built NixOS system before switching to it.
#
# modules/hosts/nebula/determinate-nix-graft.nix rewrites Determinate Nix's
# libraries, and a nix that cannot start leaves no `nrs` to fix it with. Run
# this on the system a dry build (`nrb`) printed after ">>>":
#
#   scripts/check-grafted-nix.sh /nix/store/…-nixos-system-nebula-…
#
# Nothing here touches the running system: the candidate nix is run as a
# client of the current daemon, as the engine of a scratch store, as a daemon
# on its own socket, and read-only against the real store database.
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

system=${1:?usage: check-grafted-nix.sh <built NixOS system path>}
candidate=$(readlink -f "$system/sw/bin/nix")
current=$(readlink -f /run/current-system/sw/bin/nix)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/check-grafted-nix.XXXXXX")
daemon_pid=
failures=0

cleanup() {
  [ -n "$daemon_pid" ] && kill "$daemon_pid" 2>/dev/null || true
  chmod -R u+w "$scratch" 2>/dev/null || true
  rm -rf "$scratch"
}
trap cleanup EXIT

section() { printf '\n%b%s%b\n' "$BLUE" "$1" "$NC"; }

# step <name> <command…>: run it, show pass or fail with its last line.
step() {
  local name=$1 out rc=0
  shift
  out=$("$@" 2>&1) || rc=$?
  out=$(grep -v '^warning' <<<"$out" | tail -1 | cut -c1-100 || true)
  if [ "$rc" = 0 ]; then
    printf '  %bok%b    %-44s %s\n' "$GREEN" "$NC" "$name" "$out"
  else
    printf '  %bFAIL%b  %-44s %s\n' "$RED" "$NC" "$name" "$out"
    failures=$((failures + 1))
  fi
}

same() { [ -n "$1" ] && [ "$1" = "$2" ]; }

printf 'candidate: %s\ncurrent:   %s\n' "$candidate" "$current"
if [ "$candidate" = "$current" ]; then
  printf '%bthe candidate is the nix already running; nothing was rewritten%b\n' "$YELLOW" "$NC"
fi

section "Libraries"
libstore=$(ldd "$candidate" | awk '/libnixstore/ { print $3 }')
printf '  sqlite: %s\n' "$(ldd "$libstore" | grep -o -E 'sqlite-[0-9.]+' | sort -u | tr '\n' ' ')"
printf '  krb5:   %s\n' "$(ldd "$candidate" | grep -o -E 'krb5-[0-9.]+-lib' | sort -u | tr '\n' ' ')"
printf '  glibc:  %s\n' "$(ldd "$candidate" | awk '/libc\.so\.6/ { print $3 }' | grep -o -E 'glibc-[0-9.-]+')"
step "every library resolves" bash -c "! ldd '$candidate' '$libstore' | grep -q 'not found'"

section "As a client of the running daemon"
probe() {
  printf 'derivation { name = "%s"; system = builtins.currentSystem; builder = "/bin/sh"; args = [ "-c" "echo %s > $out" ]; }' "$1" "$2"
}
step "nix --version" "$candidate" --version
step "daemon handshake" "$candidate" store info
step "evaluate nixpkgs" "$candidate" eval --impure --expr 'builtins.length (builtins.attrNames (import <nixpkgs> { }).lib)'
step "https fetch through its curl" "$candidate" store prefetch-file --json \
  https://raw.githubusercontent.com/NixOS/nixpkgs/master/COPYING
step "build" "$candidate" build --no-link --impure --expr "$(probe "client-probe-$$" client)"

section "As the engine of a scratch store"
store="$scratch/store"
step "build with a new database" "$candidate" build --store "$store" --no-link --impure \
  --expr "$(probe engine-probe engine)"
out=$("$candidate" build --store "$store" --no-link --print-out-paths --impure \
  --expr "$(probe engine-probe engine)" 2>/dev/null || true)
step "the output holds what the builder wrote" same "$(cat "$store$out" 2>/dev/null || true)" engine
step "verify contents against the database" "$candidate" store verify --store "$store" --all --no-trust
step "collect garbage" "$candidate" store gc --store "$store"

section "As a daemon on its own socket"
socket="$scratch/daemon.sock"
NIX_DAEMON_SOCKET_PATH=$socket "$candidate" daemon --store "$scratch/daemon-store" \
  >"$scratch/daemon.log" 2>&1 &
daemon_pid=$!
for _ in $(seq 1 50); do
  [ -S "$socket" ] && break
  sleep 0.1
done
step "handshake" "$candidate" store info --store "unix://$socket"
step "build through it" "$candidate" build --store "unix://$socket" --no-link --impure \
  --expr "$(probe daemon-probe daemon)"
step "query through it" "$candidate" path-info --store "unix://$socket" --all

section "The real store database, read-only"
# Read-only mode sees only what is checkpointed into db.sqlite, so recent
# paths can be missing from both answers; what matters is that they agree.
generation=$(find /nix/var/nix/profiles -maxdepth 1 -name 'system-*-link' | sort -V | head -1)
query() {
  "$1" path-info --extra-experimental-features read-only-local-store \
    --store 'local?read-only=true' -r -s -S "$(readlink -f "$generation")" 2>/dev/null | sort
}
answer=$(query "$candidate" || true)
step "same answer as the current nix ($(wc -l <<<"$answer") paths)" same "$answer" "$(query "$current" || true)"

printf '\n'
if [ "$failures" = 0 ]; then
  printf '%ball checks passed%b\n' "$GREEN" "$NC"
else
  printf '%b%s check(s) failed: do not switch to this system%b\n' "$RED" "$failures" "$NC"
  exit 1
fi
