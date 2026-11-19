_: {
  # Every telemetry and usage-reporting opt-out in one place.
  home.sessionVariables = {

    # HashiCorp's checkpoint service, called on startup by terraform,
    # terraform-ls, packer, vault, consul and nomad. It is also what
    # creates ~/.terraform.d, whose only contents are its cache and a
    # persistent random id.
    CHECKPOINT_DISABLE = "1";

    # A project's own `astro` CLI, which collects usage by default.
    ASTRO_TELEMETRY_DISABLED = "1";

    CLOUDSDK_CORE_DISABLE_USAGE_REPORTING = "true";
    DISABLE_AUTOUPDATER = "1";

    # Claude Code's telemetry stays on, because feature-flag evaluation
    # runs through the same client and Remote Control refuses without
    # it. Four variables each produce that refusal and must all stay
    # unset: CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC,
    # DISABLE_TELEMETRY, DISABLE_GROWTHBOOK and DO_NOT_TRACK.
    #
    # The cost of leaving DO_NOT_TRACK unset is that this file does not
    # cover a tool added later that adopts the standard: each such tool
    # takes the variable from a wrapper of its own instead.
    DISABLE_ERROR_REPORTING = "1";

    HF_HUB_DISABLE_TELEMETRY = "1";
    HF_HUB_DISABLE_UPDATE_CHECK = "1";

    # Orca, the app on the Mac and the runtime on a NixOS host, whose
    # user unit takes the variables listed below.
    ORCA_TELEMETRY_DISABLED = "1";

    # The nixpkgs wrapper sets the first for `pwsh` alone, and a wrapper
    # is not a contract. Nix updates PowerShell, so its release check
    # cannot be acted on.
    POWERSHELL_TELEMETRY_OPTOUT = "1";
    POWERSHELL_UPDATECHECK = "Off";

    # A strict `=== "1"` comparison, not truthiness. Its telemetry also
    # writes a `telemetry-id` file into the CLI's config directory.
    RESEND_TELEMETRY_DISABLED = "1";

    # Nix updates tflint; its release check on every run cannot be acted
    # on.
    TFLINT_DISABLE_VERSION_CHECK = "1";
  };

  my.environment.guiVariables = [
    "ASTRO_TELEMETRY_DISABLED"
    "CHECKPOINT_DISABLE"
    "CLOUDSDK_CORE_DISABLE_USAGE_REPORTING"
    "DISABLE_AUTOUPDATER"
    "DISABLE_ERROR_REPORTING"
    "HF_HUB_DISABLE_TELEMETRY"
    "HF_HUB_DISABLE_UPDATE_CHECK"
    "ORCA_TELEMETRY_DISABLED"
    "POWERSHELL_TELEMETRY_OPTOUT"
    "POWERSHELL_UPDATECHECK"
    "RESEND_TELEMETRY_DISABLED"
    "TFLINT_DISABLE_VERSION_CHECK"
  ];

  # Not here because the setting is a config key rather than a variable:
  # gh and glab (each writes it in its own module, since the config
  # default is on and a nixpkgs wrapper is not a contract), Zed's
  # telemetry.diagnostics and telemetry.metrics, Go's telemetry mode
  # file (go.nix), mise's disable_update_warning and
  # use_versions_host_track (mise.nix) and aube's updateNotifier
  # (aube.nix).
  #
  # Not here because the variable or flag is set for one program alone,
  # in its wrapper: modern-web-guidance's DISABLE_TELEMETRY
  # (pkgs/modern-web-guidance/post-install.sh), since Claude Code reads
  # the same name; DO_NOT_TRACK for bun and the other callers of
  # pkgs/lib/do-not-track.nix; and vacuum's --no-update-check
  # (openapi/vacuum.sh).
  #
  # Not here because it sits beside the program's other settings:
  # npm_config_update_notifier, in nodejs.nix.
}
