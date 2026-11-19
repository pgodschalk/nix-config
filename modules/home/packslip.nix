{ localPkgs, pkgs, ... }:
let
  inherit (localPkgs) packslip;

  toml = pkgs.formats.toml { };

  # The signer fingerprints of the jdx tools this configuration runs,
  # by repository name. Each is `ps1_` and the unpadded base32 of the
  # first 128 bits of SHA-256("packslip-signer-v1" NUL issuer NUL
  # repository id), from the GitHub Actions issuer and the repository's
  # numeric id.
  jdx = {
    communique = "ps1_bq4sb66nstwlhkfmdisfibh52u";
    fnox = "ps1_cp2vcrcijasu7i2rkks33533bi";
    hk = "ps1_snirenkjwr7m5ozgcufameodnm";
    jouet = "ps1_hrx3fozt46hvlgpmgn6fvglca4";
    mise = "ps1_nlhmwtfeufglxv5myvwvronk7a";
    mr-boxington = "ps1_75kiofc5vymr7lqn5bbrvw4myy";
    packslip = "ps1_mcx64bcghek2t4vljgb3lho3ti";
    pitchfork = "ps1_viqyd3cihvjqzxd6dsxs5hnm24";
    usage = "ps1_y24rodhma7k4rst46dcubtnztm";
  };
in
{
  home.packages = [ packslip ];

  # Pins hold `packslip install` to these signers whatever the trust
  # store has learned; `verify` takes its pins on the command line, and
  # mise keeps its own in mise.lock.
  xdg.configFile."packslip/pins.d/jdx.toml".source = toml.generate "packslip-jdx-pins.toml" {
    projects = builtins.listToAttrs (
      map (name: {
        name = "github.com/jdx/${name}";
        value.pins = [ jdx.${name} ];
      }) (builtins.attrNames jdx)
    );
  };

  my.agentSkills.storeSkills.packslip = packslip.skill;
}
