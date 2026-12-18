# A package as the built system holds it: its replacement while a graft
# (system.replaceDependencies) swaps it, otherwise the package itself.
#
# For a module that installs a grafted package or builds on one. The graft
# alone would do for a dependency, but the system's own profile is assembled
# before the rewrite: it links every file of the package it was given, and a
# replacement with fewer files (git without its Perl extras) leaves those
# links dangling. Given the replacement, the profile links what is there.
{ lib, config }:
drv:
(lib.findFirst (replacement: replacement.oldDependency == drv) {
  newDependency = drv;
} config.system.replaceDependencies.replacements).newDependency
