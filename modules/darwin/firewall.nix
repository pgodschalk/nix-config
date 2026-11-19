# The application firewall, the twin of modules/nixos/firewall.nix:
# stealth mode leaves probes and pings unanswered.
{
  networking.applicationFirewall = {
    enable = true;
    enableStealthMode = true;
  };
}
