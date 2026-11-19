# Starship settings beyond dracula/starship's theme, merged over it by
# modules/home/starship.nix. Colours come from the palette below.
{
  # The git modules start git's per-repository FSMonitor daemon
  # (core.fsmonitor) on the first prompt in a repository, and that does
  # not finish inside starship's 500 ms default.
  command_timeout = 1500;

  # Upstream's palette is hex, and starship.nix leaves it out. This one
  # names the terminal's palette slots, which hold Dracula in Dark Mode
  # and Alucard in Light Mode, so one configuration serves both Variants
  # and a prompt already drawn follows an Appearance switch. Purple is
  # slot 4, which Starship calls blue, and pink is slot 5, its purple.
  # Orange has no slot and draws as yellow. The foreground, the
  # background and the current line have none either: they are the
  # terminal's own, and a style naming one does not parse.
  #
  # In upstream's order.
  palettes.dracula = {
    comment = "bright-black";
    cyan = "cyan";
    green = "green";
    orange = "yellow";
    pink = "purple";
    purple = "blue";
    red = "red";
    yellow = "yellow";
  };

  # These four modules follow Starship's configuration reference order;
  # the Nerd Font symbols below are alphabetical.
  aws = {
    symbol = " "; # dev-aws
  };

  # Upstream's theme replaces the prompt character with a lambda. These
  # keep Starship's own chevron and change only its colour, which the
  # palette supplies. `vimcmd_symbol` stays at its default for the same
  # reason.
  character = {
    error_symbol = "[❯](bold red)";
    success_symbol = "[❯](bold green)";
  };

  gcloud = {
    symbol = " "; # dev-google
    # Starship renders this module whenever it finds a gcloud
    # configuration, and `$account` is simply empty when nobody is
    # signed in -- so a logged-out shell shows a bare "on |cloud|" with
    # nothing after it. That happens by default here, because
    # CLOUDSDK_CONFIG points at a throwaway directory outside the work
    # tree (the work layer's home/gcloud.nix) and gcloud writes an
    # `active_config` into it on the first invocation, which is enough
    # to trigger the module.
    #
    # This is Starship's own default format wrapped in `( )`, which
    # makes the whole group conditional: with no account there is
    # nothing to render, so the module disappears entirely rather than
    # showing a lone symbol.
    format = "(on [$symbol$account(@$domain)(\\($region\\))]($style) )";
  };

  hostname = {
    ssh_symbol = " "; # dev-ssh
  };

  # --- Nerd Font symbols ----------------------------------------------
  #
  # Starship's defaults are mostly emoji, which sit badly in a monospace
  # terminal: they are double-width, they come from the system emoji
  # font rather than the prompt's, and they do not take the palette's
  # colour. These replace them with Nerd Font glyphs from the font the
  # terminals already use (SFMonoTerminal Nerd Font, which carries every
  # Nerd Font set).
  #
  # **Devicons (`dev-*`) wherever a real logo exists**, which is most of
  # them and is also the set Starship's own defaults already use for
  # nodejs and erlang. `custom-fennel` and `linux-*` fill two gaps in
  # the same spirit. Where no logo exists at all -- buf, meson, xmake,
  # pixi, opa, quarto, mojo, raku, red and the non-language modules --
  # the nearest Material Design concept glyph is used instead, since a
  # wrong logo is worse than a neutral icon. Each line names the glyph
  # it came from.
  #
  # Deliberately left alone: git_branch, fossil_branch, hg_branch and
  # pijul_channel keep the Powerline branch glyph (U+E0A0); battery,
  # azure and pulumi are already Nerd Font; character keeps its chevrons
  # (see above); and daml, odin and vlang keep their plain-text symbols,
  # having no glyph anywhere.
  #
  # A `style` here replaces a Starship default that is a fixed
  # 256-colour index, a hex or a slot outside the palette's roles, with
  # the palette's nearest role, or with bold alone where the default is
  # white.

  buf = {
    symbol = "󰏗 "; # md-package_variant_closed
  };

  bun = {
    symbol = " "; # dev-bun
  };

  c = {
    symbol = " "; # dev-c
    style = "bold green";
  };

  claude_cost = {
    symbol = "󰄔 "; # md-cash
  };

  claude_model = {
    symbol = "󰚩 "; # md-robot
  };

  cmake = {
    symbol = " "; # dev-cmake
  };

  cobol = {
    symbol = " "; # dev-cobol
  };

  conda = {
    symbol = " "; # dev-anaconda
  };

  container = {
    symbol = "󰆧 "; # md-cube_outline
  };

  cpp = {
    symbol = " "; # dev-cplusplus
    style = "bold green";
  };

  crystal = {
    symbol = " "; # dev-crystal
  };

  dart = {
    symbol = " "; # dev-dart
  };

  deno = {
    symbol = " "; # dev-denojs
  };

  direnv = {
    symbol = "󱁿 "; # md-folder_cog
    style = "bold orange";
  };

  docker_context = {
    symbol = " "; # dev-docker
  };

  dotnet = {
    symbol = " "; # dev-dotnet
  };

  elixir = {
    symbol = " "; # dev-elixir
  };

  elm = {
    symbol = " "; # dev-elm
  };

  fennel = {
    symbol = " "; # custom-fennel
  };

  fill = {
    style = "comment";
  };

  fortran = {
    symbol = " "; # dev-fortran
  };

  git_commit = {
    tag_symbol = "󰓹 "; # md-tag
  };

  gleam = {
    symbol = " "; # dev-gleam
    style = "bold pink";
  };

  golang = {
    symbol = " "; # dev-go
  };

  gradle = {
    symbol = " "; # dev-gradle
    style = "bold cyan";
  };

  guix_shell = {
    symbol = " "; # linux-gnu_guix
  };

  haskell = {
    symbol = " "; # dev-haskell
  };

  haxe = {
    symbol = " "; # dev-haxe
    style = "bold orange";
  };

  helm = {
    symbol = " "; # dev-helm
    style = "bold";
  };

  java = {
    symbol = " "; # dev-java
  };

  jobs = {
    symbol = "󰃖 "; # md-briefcase
  };

  julia = {
    symbol = " "; # dev-julia
  };

  kotlin = {
    symbol = " "; # dev-kotlin
  };

  kubernetes = {
    # Show a cluster for every context *except* OrbStack's. OrbStack
    # always has a context, so without this the module renders in every
    # prompt and says nothing useful.
    #
    # Starship has no "exclude" option -- `contexts`/`context_aliases`
    # can only rename -- so this aliases orbstack to the empty string
    # and wraps the module's own default format in `( )`. A conditional
    # group renders nothing when the variables inside it are empty, so
    # an empty context makes the whole thing, symbol and trailing "in"
    # included, disappear. Same technique as the [gcloud] block above.
    format = "([$symbol$context( \\($namespace\\))]($style) in )";
    disabled = false;
    symbol = " "; # dev-kubernetes

    # `contexts` with `context_alias`, not the older `context_aliases`
    # map -- that spelling is deprecated and warns at every prompt:
    #   "Usage of 'context_aliases' is deprecated and will be removed in
    #   2.0"
    # `context_pattern` is a regex, anchored here so it cannot catch
    # some other context that merely contains the word.
    contexts = [
      {
        context_pattern = "^orbstack$";
        context_alias = "";
      }
    ];
  };

  lua = {
    symbol = " "; # dev-lua
  };

  maven = {
    symbol = " "; # dev-maven
    style = "bold cyan";
  };

  memory_usage = {
    symbol = "󰍛 "; # md-memory
    style = "comment";
  };

  meson = {
    symbol = "󰋘 "; # md-hexagon
  };

  mise = {
    disabled = false;
    # Without `$health`, which runs `mise doctor` at every prompt.
    format = "on [$symbol]($style) ";
    symbol = "󰦬 "; # md-toolbox
  };

  mojo = {
    symbol = "󰈸 "; # md-fire
    style = "bold orange";
  };

  nats = {
    symbol = "󰇮 "; # md-email
  };

  netns = {
    symbol = "󰌘 "; # md-lan_connect
  };

  nim = {
    symbol = " "; # dev-nim
  };

  nix_shell = {
    symbol = " "; # dev-nixos
  };

  ocaml = {
    symbol = " "; # dev-ocaml
  };

  odin = {
    style = "bold purple";
  };

  opa = {
    symbol = "󰕥 "; # md-shield_check
  };

  openstack = {
    symbol = " "; # dev-openstack
  };

  os = {
    style = "bold";
  };

  package = {
    symbol = "󰏖 "; # md-package_variant
    style = "bold orange";
  };

  perl = {
    symbol = " "; # dev-perl
    style = "bold green";
  };

  php = {
    symbol = " "; # dev-php
    style = "bold purple";
  };

  pixi = {
    symbol = "󰏓 "; # md-package
  };

  purescript = {
    symbol = " "; # dev-purescript
    style = "bold";
  };

  python = {
    symbol = " "; # dev-python
  };

  quarto = {
    symbol = "󰈙 "; # md-file_document
    style = "bold cyan";
  };

  raku = {
    symbol = "󱖉 "; # md-butterfly
    style = "bold green";
  };

  red = {
    symbol = "󰔶 "; # md-triangle
  };

  rlang = {
    symbol = " "; # dev-r
  };

  ruby = {
    symbol = " "; # dev-ruby
  };

  rust = {
    symbol = " "; # dev-rust
  };

  scala = {
    symbol = " "; # dev-scala
  };

  shell = {
    style = "bold";
  };

  shlvl = {
    symbol = "󰹹 "; # md-arrow_up_down
  };

  solidity = {
    symbol = " "; # dev-solidity
  };

  spack = {
    symbol = " "; # dev-spack
  };

  status = {
    symbol = "󰅙 "; # md-close_circle
    not_executable_symbol = "󰜺 "; # md-cancel
    not_found_symbol = "󰡯 "; # md-file_question
    sigint_symbol = "󰹇 "; # md-hand_back_right
    signal_symbol = "󰉁 "; # md-flash
  };

  sudo = {
    symbol = "󰯄 "; # md-shield_key
  };

  swift = {
    symbol = " "; # dev-swift
    style = "bold orange";
  };

  terraform = {
    symbol = " "; # dev-terraform
    style = "bold purple";
  };

  typst = {
    symbol = " "; # linux-typst
    style = "bold cyan";
  };

  vagrant = {
    symbol = " "; # dev-vagrant
  };

  vcsh = {
    symbol = " "; # dev-git
  };

  xmake = {
    symbol = "󱌣 "; # md-hammer_wrench
  };

  zig = {
    symbol = " "; # dev-zig
  };

}
