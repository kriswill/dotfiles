{ inputs, ... }:
{
  # Swap nixpkgs' sqlite and krb5 into Determinate Nix in place of the older
  # copies it is built with. Determinate Nix comes prebuilt from FlakeHub
  # against its own nixpkgs pin (../../nixos/determinate.nix says why that pin
  # is not followed), so its libraries lag ours:
  #
  #   sqlite 3.53.3   libnixstore        three heap overflows fixed in 3.54.0
  #                                      (CVE-2026-119373, -119374, -119379)
  #                                      and a shell injection (-119586)
  #   krb5 1.22.2     via its curl       CVE-2026-111423 (fixed in 1.22.3)
  #                                      and CVE-2026-107778
  #
  # Nix does not reach that code: it opens only databases it wrote itself and
  # uses krb5 only as an HTTP client. The swap takes the old libraries out of
  # the system all the same, so the scan has nothing to report.
  #
  # The replacements are our nixpkgs' fixed sources and patches built with
  # Determinate's toolchain, not our own packages. Ours are linked against a
  # newer glibc (2.44) than Determinate Nix runs on (2.42), and a process
  # loads one glibc: swapped in directly, nix died at start with "version
  # GLIBC_2.44 not found (required by libsqlite3.so)" (2026-12-17). So this
  # compiles sqlite and krb5 once, a few minutes. Both keep their library
  # names and ABI, and store names of the same length (which the rewrite
  # needs). replaceDependencies copies the Determinate Nix packages and the
  # tools that wrap them (nixos-rebuild, nixos-option, comma, the GRUB
  # installer), about 40 paths, and rewrites their references.
  #
  # This rewrites the Nix that builds the system. Before switching to a
  # change here, run the rewritten nix out of the dry build with
  # scripts/check-grafted-nix.sh (knowledge/modules/determinate-nix-graft.md).
  # If a switch ever leaves nix broken, boot the previous generation.
  #
  # Each swap turns itself off when Determinate's copy reaches the fixed
  # version, and every evaluation (nrb, nrs) then prints a warning that says
  # what to remove: one library's entry while the other is still swapped, the
  # whole graft once neither is. A swap is also skipped, with a warning, when
  # our source could not replace theirs (not yet fixed either, or a store
  # name of another length).
  configurations.nixos.nebula.module =
    { pkgs, lib, ... }:
    let
      # The nixpkgs Determinate Nix is built from.
      theirs =
        inputs.determinate.inputs.nix.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      # `output` is the one output of each that Determinate Nix's closure
      # holds; `attrs` are extra overrides for our build of it.
      libraries = [
        {
          name = "sqlite";
          output = "out";
          fixedIn = "3.54.0";
          # The suite is most of the build (1:49 for 991,841 tests, which
          # 3.54.1 passed with this toolchain on 2026-12-17).
          # scripts/check-grafted-nix.sh exercises the result instead.
          attrs.doCheck = false;
        }
        {
          name = "krb5";
          output = "lib";
          fixedIn = "1.22.3";
        }
      ];
      # Takes the package set to read our side from, so the overlay below can
      # ask with `prev` and not recurse through `pkgs`.
      state =
        ours: library:
        let
          old = theirs.${library.name};
          # Our source and patches, their compiler and glibc.
          new = old.overrideAttrs (
            {
              inherit (ours.${library.name}) version src;
              patches = ours.${library.name}.patches or [ ];
            }
            // library.attrs or { }
          );
        in
        library
        // {
          inherit old new;
          stale = lib.versionOlder old.version library.fixedIn;
          usable =
            lib.versionAtLeast new.version library.fixedIn
            && builtins.stringLength old.name == builtins.stringLength new.name;
        };
      swapped = ours: builtins.filter (l: l.stale && l.usable) (map (state ours) libraries);
      states = map (state pkgs) libraries;
      skipped = builtins.filter (l: l.stale && !l.usable) states;
      retired = builtins.filter (l: !l.stale) states;
      stale = builtins.filter (l: l.stale) states;
      names = lib.concatMapStringsSep " and " (l: l.name);
      this = "modules/hosts/nebula/determinate-nix-graft.nix";
    in
    {
      # The patched rewriter while the graft is on; see ./ffmpeg-graft.nix
      # for why the check has this shape.
      nixpkgs.overlays = [
        (final: prev: {
          replaceDirectDependencies =
            if swapped prev != [ ] then
              (inputs.replace-dependencies.overlays.default final prev).replaceDirectDependencies
            else
              prev.replaceDirectDependencies;
        })
      ];
      system.replaceDependencies.replacements = map (l: {
        oldDependency = l.old.${l.output};
        newDependency = l.new.${l.output};
      }) (swapped pkgs);
      warnings =
        map (
          l:
          "determinate-nix-graft: Determinate Nix is built with ${l.old.name}, older than the fixed ${l.fixedIn}, but nixpkgs' ${l.new.name} source can't be swapped in for it (not fixed either, or a store name of another length). The old ${l.name} stays in the system until that changes. See ${this}."
        ) skipped
        # Some swaps are done and others still on: name the entries to drop.
        ++ lib.optional (retired != [ ] && stale != [ ]) ''
          determinate-nix-graft: Determinate Nix now ships ${
            lib.concatMapStringsSep " and " (l: "${l.old.name} (fixed in ${l.fixedIn})") retired
          }, so the ${names retired} swap is off. The ${names stale} swap is still on. To tidy up:
            1. In ${this}, remove the ${
              lib.concatMapStringsSep " and " (l: "`${l.name}`") retired
            } entry from `libraries` and its row from the table in the header comment.
            2. Update the description and the "Retirement" bullet in knowledge/modules/determinate-nix-graft.md.
            3. Run nrb: the change list should be empty.
        ''
        # Nothing left to swap: the whole graft can go.
        ++ lib.optional (stale == [ ]) ''
          determinate-nix-graft: Determinate Nix now ships ${
            lib.concatMapStringsSep " and " (l: "${l.old.name} (fixed in ${l.fixedIn})") states
          }, so the graft does nothing. To remove it:
            1. git rm ${this} knowledge/modules/determinate-nix-graft.md scripts/check-grafted-nix.sh
            2. In flake.nix, take "Determinate Nix" out of the comment on the replace-dependencies input. Keep the input: it stays between grafts.
            3. In knowledge/decisions/ffmpeg-git-grafts.md, say when the Determinate Nix graft was retired and unlink the deleted page (rg determinate-nix-graft knowledge finds every mention).
            4. Add a line to knowledge/modules/log.md, then run: okf index && okf validate
            5. Run nrb: the change list should be empty, because the graft was already off.
        '';
    };
}
