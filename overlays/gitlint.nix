_final: prev: {
  # TEMPORARY — nixpkgs' new Python metadata check compares a package's pname
  # with its project name. gitlint is built from gitlint-core but was named
  # "gitlint", so the build fails with "No package metadata was found for
  # gitlint" (nixpkgs 08188e7, 2026-12-26). Same change as the upstream fix,
  # NixOS/nixpkgs#607565, merged later that day; it switches itself off once
  # our pin has it. Delete this file then.
  gitlint =
    if prev.gitlint.pname == "gitlint" then
      prev.gitlint.overridePythonAttrs { pname = "gitlint-core"; }
    else
      prev.gitlint;
}
