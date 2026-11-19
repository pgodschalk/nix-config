{ config, pkgs, ... }:
{
  # tflint otherwise installs its plugins into ~/.tflint.d/plugins.
  home.sessionVariables.TFLINT_PLUGIN_DIR = "${config.xdg.dataHome}/tflint/plugins";

  my.environment.guiVariables = [ "TFLINT_PLUGIN_DIR" ];

  my = {
    languages.hcl = {
      servers = [
        "terraform-ls"
        "tflint"
      ];
      zed = {
        name = "Terraform";
        extensions = [ "terraform" ];
        language_servers = [
          "terraform-ls"
          "tflint"
          "..."
        ];
      };
    };

    languageServers = {
      # terraform-ls formats by shelling out to a CLI and reads its path
      # from the initialization options.
      terraform-ls = {
        command = "terraform-ls";
        args = [ "serve" ];
        config.terraform.path = "${pkgs.terraform}/bin/terraform";
        packages = [
          pkgs.terraform-ls

          # Load-bearing: terraform-ls formats by shelling out to a CLI,
          # and without one it still advertises the capability and
          # silently returns no edits. BUSL-1.1, so it needs an
          # allowUnfreePredicate entry; terraform-ls itself is MPL-2.0
          # and needs none.
          pkgs.terraform
        ];
        helix.builtin = true;
        agents.extensionToLanguage = {
          ".tf" = "terraform";
          ".tfvars" = "terraform-vars";
        };
        # The profile's copy, a path that holds on a remote host too.
        zed = {
          config = "initialization_options";
          initialization_options.terraform.path = "${config.home.profileDirectory}/bin/terraform";
        };
      };
      tflint = {
        command = "tflint";
        args = [ "--langserver" ];
        packages = [ pkgs.tflint ];
        zed.extensions = [ "tflint" ];
      };
    };
  };
}
