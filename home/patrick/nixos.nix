# The NixOS half: what a NixOS host's home adds to the portable and
# headless Linux ones, beside the units and packages its system modules
# provide.
{
  imports = [
    ../../modules/home/nixos/appearance.nix
    ../../modules/home/nixos/agents/clauth.nix
    ../../modules/home/nixos/onepassword.nix
    ../../modules/home/nixos/agents/orca.nix
    ../../modules/home/nixos/jujutsu.nix
    ../../modules/home/nixos/pitchfork.nix
    ../../modules/home/nixos/secret-cache.nix
    ../../modules/home/nixos/ssh.nix
    ../../modules/home/nixos/zed.nix
  ];
}
