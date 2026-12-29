{ inputs, ... }:
{
  # Swap a git built without Perl into nebula's system in place of nixpkgs'
  # git. Nothing here is wrong with git itself: its Perl extras pull three
  # Perl modules with open criticals into every closure that holds git
  # (cbissues, dots-adopt, pass, nix-prefetch-git, nixpkgs-review, nix-update,
  # the battlenet backup, the Hermes gateway):
  #
  #   CGI 4.59              gitweb             four CVEs fixed in 5.00
  #   IO-Socket-SSL 2.083   git send-email     CVE-2026-129892, no fixed
  #                                            release on 2026-12-17
  #                                            (affected up to 2.099)
  #   Mozilla-CA 20230821   via IO-Socket-SSL  CVE-2026-113812, fixed in
  #                                            20261020
  #
  # `perlSupport = false` drops gitweb, git send-email, git instaweb, the cvs
  # and arch importers, git-credential-netrc and git-jump. None of them is
  # used here. The replacement has fewer files than the git it replaces, so
  # what installs git into the system profile takes the replacement itself
  # (lib/grafted.nix in modules/nixos/{git,neovim}.nix): a profile built on
  # the full git would keep links to files the swap removes (git-jump and
  # git-credential-netrc dangled in sw/bin until 2026-12-17). Everything else is the same git, built from the same source,
  # under the same store name, so replaceDependencies can swap it in without
  # an overlay on `git` (which would rebuild every package that uses git at
  # build time).
  #
  # ./hermes-agent.nix reads this list to hand Hermes the same git.
  #
  # Once nixpkgs ships CGI and Mozilla-CA fixed and an IO-Socket-SSL past
  # the affected range, the list goes empty and a warning says to delete
  # this file. Nobody has seen the IO-Socket-SSL fix yet, so until then a
  # second warning asks for a look whenever nixpkgs moves that module.
  # knowledge/decisions/ffmpeg-git-grafts.md
  configurations.nixos.nebula.module =
    { pkgs, lib, ... }:
    let
      vulnerable =
        perlPackages:
        lib.versionOlder perlPackages.CGI.version "5.00"
        || lib.versionOlder perlPackages.MozillaCA.version "20261020"
        || !lib.versionOlder "2.099" perlPackages.IOSocketSSL.version;
      needed = vulnerable pkgs.perlPackages;
      fixed = pkgs.git.override { perlSupport = false; };
    in
    {
      # The patched rewriter (flakes/replace-dependencies) while the graft is
      # on: it also rewrites compiler-garbled store paths, can't unsort a NAR,
      # and keeps package identity for nixploit. The check picks the value,
      # never the attribute name: nixpkgs.overlays can't depend on pkgs, and
      # an overlay's names can't depend on prev, or evaluation recurses.
      nixpkgs.overlays = [
        (final: prev: {
          replaceDirectDependencies =
            if vulnerable prev.perlPackages then
              (inputs.replace-dependencies.overlays.default final prev).replaceDirectDependencies
            else
              prev.replaceDirectDependencies;
        })
      ];
      system.replaceDependencies.replacements = lib.optionals needed (
        map (output: {
          oldDependency = pkgs.git.${output};
          newDependency = fixed.${output};
        }) pkgs.git.outputs
      );
      warnings =
        lib.optional (!needed)
          "nixpkgs now ships CGI ${pkgs.perlPackages.CGI.version}, IO-Socket-SSL ${pkgs.perlPackages.IOSocketSSL.version} and Mozilla-CA ${pkgs.perlPackages.MozillaCA.version}, so the Perl-free git graft is switched off. Check that IO-Socket-SSL ${pkgs.perlPackages.IOSocketSSL.version} really fixes CVE-2026-129892 (it is only known to be past the affected range), then delete modules/hosts/nebula/git-graft.nix (see knowledge/decisions/ffmpeg-git-grafts.md)."
        ++
          lib.optional (needed && pkgs.perlPackages.IOSocketSSL.version != "2.083")
            "nixpkgs moved IO-Socket-SSL to ${pkgs.perlPackages.IOSocketSSL.version}. If that release fixes CVE-2026-129892, record it in modules/hosts/nebula/git-graft.nix (the header and `vulnerable`).";
    };
}
