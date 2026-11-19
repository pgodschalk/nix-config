{
  description = "Empty stand-in for the private work layer";

  # For building nix-config without access to the work repository:
  #   --override-input work path:./stubs/work
  #
  # Every attribute the real layer exports, so a host importing any of
  # them still evaluates.
  outputs = _: {
    darwinModules.default = { };
    homeModules.default = { };
    nixosModules.default = { };
  };
}
