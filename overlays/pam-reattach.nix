# On darwin, build pam_reattach for arm64 AND x86_64, and link it against no
# libpam. sudo_local (modules/darwin/core.nix, modules/darwin/pam-tid-gate.nix)
# loads this module into every sudo, including the x86_64 sudo that an Intel
# (Rosetta) process starts: posix_spawn hands a universal binary like
# /usr/bin/sudo the caller's architecture. nixpkgs builds the module for the
# host arch only, so that sudo's OpenPAM couldn't load it, and pam_start failed
# with "sudo: unable to initialize PAM: Undefined error: 0" before any
# authentication. On work, Lansweeper's x86_64 IT agent hit this on every start,
# aborted, and launchd restarted it every ~10 s.
#
# No libpam: nixpkgs links the module to its own openpam (arm64 only), which
# also put a second libpam in sudo beside the system one that pam_tid uses.
# Here the four libpam symbols it calls are left undefined (-U), so dyld binds
# them to the libpam already in the process: Apple's, in sudo.
# flakes/pam-tid-gate's module follows the same rule. openpam stays in
# buildInputs for its headers (and FindPAM).
#
# Linux passes through untouched: pam_reattach is darwin-only.
_final: prev:
prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
  pam-reattach = prev.pam-reattach.overrideAttrs (old: {
    cmakeFlags =
      builtins.filter (f: !prev.lib.hasPrefix "-DCMAKE_OSX_ARCHITECTURES" f) old.cmakeFlags
      ++ [ (prev.lib.cmakeFeature "CMAKE_OSX_ARCHITECTURES" "arm64;x86_64") ];

    postPatch = (old.postPatch or "") + ''
      substituteInPlace CMakeLists.txt --replace-fail \
        'target_link_libraries(pam_reattach reattach pam)' \
        'target_link_libraries(pam_reattach reattach)
      target_link_options(pam_reattach PRIVATE
        "LINKER:-U,_pam_get_user" "LINKER:-U,_pam_strerror"
        "LINKER:-U,_openpam_get_option" "LINKER:-U,__openpam_log")'
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      so=$out/lib/pam/pam_reattach.so
      for arch in arm64 x86_64; do
        lipo "$so" -verify_arch "$arch" || { echo "pam_reattach.so lacks $arch" >&2; exit 1; }
      done
      if otool -L "$so" | grep -q libpam; then
        echo "pam_reattach.so must not link a libpam" >&2
        exit 1
      fi
      for arch in arm64 x86_64; do
        nm -arch "$arch" -gU "$so" | grep -q ' _pam_sm_authenticate$'
      done
      runHook postInstallCheck
    '';
  });
}
