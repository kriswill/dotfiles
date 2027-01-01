# shellcheck shell=bash
# shellcheck disable=SC2154 # prefix, targetOffset: stdenv sets them
#
# Makes FTLC's objects and static libraries work outside the build that made
# them.
#
# An FTLC object is its source text plus the absolute path and hash of every
# header it read, and the headers are read again at the link. A library's own
# headers are in the build directory, which is gone by then, so linking an
# installed lib.a would fail: "was compiled with '/build/…/zutil.h', which is
# gone: compile it again".
#
# So the build runs in a directory whose path is padded to the length of a path
# in the output. Afterwards the headers the installed objects name are copied
# there, and one path is replaced by the other byte for byte. Nothing moves
# inside the objects, so this doesn't depend on their format.

ftlcHeaderDir=/share/ftlc-headers

appendToVar prePhases ftlcPaddedTreePhase
fixupOutputHooks+=(ftlcRelocateObjects)
addEnvHooks "$targetOffset" ftlcMapHeaders

# __FILE__ in a library's own sources is a path in its output now, which would
# pull the library into the closure of every program linked with it. The map
# that hides the build directory (below) is in the objects too, but a link goes
# by its first object's alone, so the library's users have to bring it along.
ftlcMapHeaders() {
    local dir
    for dir in "$1$ftlcHeaderDir"*; do
        [[ ! -d "$dir" ]] || export NIX_CFLAGS_COMPILE+=" -fmacro-prefix-map=$dir=/build"
    done
}

ftlcPaddedTreePhase() {
    local output path top length=0
    for output in $(getAllOutputNames); do
        path=${!output}
        ((${#path} <= length)) || length=${#path}
    done
    length=$((length + ${#ftlcHeaderDir}))

    top=$(pwd -P)
    local pad=$((length - ${#top} - 1))
    if ((pad < 1 || pad > 255)); then
        echo "ftlc: can't pad the build directory $top to $length characters; installed objects won't link" >&2
        return 0
    fi

    ftlcTree=$top/$(printf '%*s' "$pad" '' | tr ' ' _)
    mkdir "$ftlcTree"
    cd "$ftlcTree" || return 1

    # __FILE__ shouldn't show the padding.
    export NIX_CFLAGS_COMPILE="${NIX_CFLAGS_COMPILE-} -fmacro-prefix-map=$ftlcTree=/build"
}

ftlcRelocateObjects() {
    [[ -n "${ftlcTree-}" && -d "$prefix" ]] || return 0

    local -a objects=()
    mapfile -d '' -t objects < <(LC_ALL=C grep -rlZaF 'ftlc-unit 1' "$prefix")
    ((${#objects[@]})) || return 0

    local dest=$prefix$ftlcHeaderDir
    while ((${#dest} < ${#ftlcTree})); do dest+=_; done

    echo "ftlc: moving the headers of ${#objects[@]} installed file(s) to $dest"
    local header
    local -a headers=()
    while IFS= read -r header; do
        case "$header" in
            "$ftlcTree"/*) headers+=(".${header#"$ftlcTree"}") ;;
            "$NIX_STORE"/*) ;;
            *)
                echo "ftlc: an installed object needs $header, which won't outlive this build" >&2
                return 1
                ;;
        esac
    done < <(LC_ALL=C grep -ahoE '^[0-9a-f]{16} /.+$' "${objects[@]}" | cut -d' ' -f2- | sort -u)

    # The link looks headers up again by the include paths of the compile, such
    # as build/../include or a directory of symlinks. So every directory and
    # symlink of the tree comes along, or those wouldn't resolve.
    # (-P: tar would otherwise make links with .. in two steps, by way of a
    # mode 0 file that not every filesystem lets it open.)
    mkdir -p "$dest"
    {
        (cd "$ftlcTree" && find . \( -type d -o -type l \) -print0)
        ((${#headers[@]} == 0)) || printf '%s\0' "${headers[@]}"
    } | tar -C "$ftlcTree" --null --no-recursion -T - \
        --transform "flags=s;s|^${ftlcTree//./\\.}|$dest|" -cf - | tar -C "$dest" -xPf -
    chmod -R u+w "$dest"
    find "$dest" -xtype l -delete

    LC_ALL=C sed -i "s|${ftlcTree//./\\.}|$dest|g" "${objects[@]}"
}
