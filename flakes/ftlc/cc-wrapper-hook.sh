# shellcheck shell=bash
# shellcheck disable=SC2034,SC2154 # cc-wrapper.sh's variables
#
# Sourced by nixpkgs' cc-wrapper.sh just before it runs the compiler with
# extraBefore, params and extraAfter.

# Drop what nixpkgs adds and FTLC refuses as unknown. The user's own flags stay:
# an error about one of those is for them to see.
ftlcDropUnknown() {
    local -n flags=$1
    local -a kept=()
    local i
    for ((i = 0; i < ${#flags[@]}; i++)); do
        case "${flags[i]}" in
            -B* | -frandom-seed=*) ;;
            -iframework) i=$((i + 1)) ;;
            *) kept+=("${flags[i]}") ;;
        esac
    done
    flags=(${kept[@]+"${kept[@]}"})
}
ftlcDropUnknown extraBefore
ftlcDropUnknown extraAfter

case "${params[0]-}" in
    run)
        # Options go after `run`, and what follows the file is the program's:
        # take that as given, before cc-wrapper's filters.
        params=("${@:2}")
        extraBefore=(run ${extraBefore[@]+"${extraBefore[@]}"} ${extraAfter[@]+"${extraAfter[@]}"})
        extraAfter=()
        ;;
    help)
        extraBefore=()
        extraAfter=()
        ;;
    upgrade | install | uninstall)
        echo "ftlc: '${params[0]}' would write to the Nix store; change the package instead" >&2
        exit 1
        ;;
esac

# g++ compiles a .c file as C++. FTLC has one driver, which goes by extension.
if [[ "$compiler" == *++ && " ${params[*]-} " != *" -x"* ]]; then
    ftlcParams=()
    ftlcPrevious=
    for p in ${params[@]+"${params[@]}"}; do
        case "$ftlcPrevious $p" in
            "-o "* | -M[FTQ]" "* | "-include "* | *" -"*) ftlcParams+=("$p") ;;
            *.c) ftlcParams+=(-x c++ "$p" -x none) ;;
            *) ftlcParams+=("$p") ;;
        esac
        ftlcPrevious=$p
    done
    params=(${ftlcParams[@]+"${ftlcParams[@]}"})
fi

# FTLC takes every core unless told otherwise.
if [[ -z "${FTLC_JOBS-}" && "${NIX_BUILD_CORES:-0}" -gt 0 ]]; then
    export FTLC_JOBS=$NIX_BUILD_CORES
fi
