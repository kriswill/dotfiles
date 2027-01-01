# ftlc in nixpkgs' own cc-wrapper, so buildInputs, NIX_CFLAGS_COMPILE,
# hardeningDisable and the rest act as they do with gcc.
{
  stdenv,
  wrapBintoolsWith,
  wrapCCWith,
  ftlc-unwrapped,
}:
(wrapCCWith {
  cc = ftlc-unwrapped;
  # FTLC brings its own C library and linker. No libc here keeps glibc's and
  # the SDK's headers out of its search path; bintools are for ar and friends.
  libc = null;
  bintools = wrapBintoolsWith {
    inherit (stdenv.cc.bintools) bintools;
    libc = null;
  };
  extraBuildCommands = ''
    cp ${./cc-wrapper-hook.sh} "$out/nix-support/cc-wrapper-hook"
  '';
}).overrideAttrs
  (old: {
    # cc-wrapper only looks for compilers named gcc and clang. Wrap ours under
    # its own name, which $CC and $CXX get, and alias the usual ones to it.
    installPhase = old.installPhase + ''
      wrap ftlc "$wrapper" "$ccPath/ftlc"
      wrap ftlc++ "$wrapper" "$ccPath/ftlc++"
      export named_cc=ftlc named_cxx=ftlc++
      ln -s ftlc "$out/bin/cc"
      ln -s ftlc "$out/bin/gcc"
      ln -s ftlc++ "$out/bin/c++"
      ln -s ftlc++ "$out/bin/g++"
    '';
    env = old.env // {
      # nixpkgs' gcc is patched to keep store paths out of __FILE__. FTLC isn't,
      # so it needs the prefix maps clang gets.
      useMacroPrefixMap = true;
    };
  })
