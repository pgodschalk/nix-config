{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # mr-boxington, a build cache for Cargo.
  inherit (localPkgs) mbx;

  # rustc's sysroot with cargo beside it. rust-analyzer runs cargo
  # through rustup's proxy whenever $CARGO_HOME/bin holds one, with
  # RUSTUP_TOOLCHAIN naming the sysroot, and rustup fails on a sysroot
  # without a cargo of its own. The wrapper comes first so `bin/rustc`
  # is the profile's; `lib` and `libexec` come from the unwrapped rustc.
  sysroot = pkgs.symlinkJoin {
    name = "rust-analyzer-sysroot-${pkgs.rustc.version}";
    paths = [
      pkgs.rustc
      pkgs.rustc.unwrapped
      pkgs.cargo
    ];
  };

  # The sysroot under the profile, for Zed's settings on a remote host.
  sysrootLink = pkgs.linkFarm "rust-analyzer-sysroot-profile" [
    {
      name = "share/rust-analyzer/sysroot";
      path = sysroot;
    }
  ];

  # What both editors give rust-analyzer, with the Cargo shim's and the
  # sysroot's paths.
  #
  # `targetDir` gives the server a target directory of its own, so its
  # `cargo check` and a build in the terminal neither wait on one lock
  # nor, where a project pins another toolchain through mise, rebuild
  # what the other built. Background checks go through mr-boxington's
  # Cargo shim, with the arguments `mbx setup` writes.
  # `target/rust-analyzer` is the directory `targetDir = true` picks.
  analyzerConfig = cargoShim: sysrootPath: {
    cargo = {
      sysroot = sysrootPath;
      targetDir = true;
    };
    check.overrideCommand = [
      cargoShim
      "check"
      "--workspace"
      "--all-targets"
      "--target-dir"
      "target/rust-analyzer"
      "--message-format=json"
    ];
    # With the two hints Helix bundles that differ from rust-analyzer's
    # defaults, so both editors show them alike.
    inlayHints = {
      closingBraceHints.minLines = 10;
      closureReturnTypeHints.enable = "always";
      discriminantHints.enable = "fieldless";
      lifetimeElisionHints = {
        enable = "skip_trivial";
        useParameterNames = true;
      };
    };
  };

  lldb = pkgs.vscode-extensions.vadimcn.vscode-lldb;

  # CodeLLDB, the debug adapter Zed's settings name for Rust, C and
  # C++, under the profile so the path holds on a remote host as well.
  codelldb = pkgs.linkFarm "codelldb-profile" [
    {
      name = "share/codelldb";
      path = "${lldb}/share/vscode/extensions/vadimcn.vscode-lldb";
    }
  ];

  profile = config.home.profileDirectory;
in
{
  home.sessionVariables = {
    # Both default to a hidden directory in the home directory. mise's
    # Rust backend installs rustup and its proxies here, and honours
    # the same two variables.
    CARGO_HOME = "${config.xdg.dataHome}/cargo";
    RUSTUP_HOME = "${config.xdg.dataHome}/rustup";

    # mbx's own build view is fixed truecolor; `plain` hands the
    # terminal Cargo's output, which draws in its palette.
    MBX_DISPLAY = "plain";
  };

  my = {
    environment = {
      shellOnlyVariables = [ "MBX_DISPLAY" ];
      guiVariables = [
        "CARGO_HOME"
        "RUSTUP_HOME"
      ];
    };

    # mbx's cache, at its default under the cache directory, and the
    # crates and git dependencies Cargo downloads into CARGO_HOME. The
    # rest of CARGO_HOME stays read-only: its bin is on PATH, and Cargo
    # goes without its last-use database when it cannot write it.
    claudeCode = {
      sandboxWritePaths = [
        "${config.xdg.cacheHome}/mbx"
        "${config.xdg.dataHome}/cargo/registry"
        "${config.xdg.dataHome}/cargo/git"
        # Where `cargo deny` keeps the advisory databases it clones.
        "${config.xdg.dataHome}/cargo/advisory-dbs"
      ];
      # The locks Cargo takes around the registry, so a sandboxed build
      # and rust-analyzer's own do not write it at once.
      sandboxWriteFiles = map (name: "${config.xdg.dataHome}/cargo/${name}") [
        ".package-cache"
        ".package-cache-mutate"
      ];
      sandboxDomains = [
        # crates.io's sparse index and its downloads.
        "index.crates.io"
        "static.crates.io"
        # `cargo deny check` clones RustSec's advisory database from
        # GitHub. GitHub also takes a push made with a token the command
        # brings itself, so it is a way out for whatever it can read.
        "github.com"
      ];
    };

    languages.rust = {
      # A floor: rust-analyzer loads a workspace through `cargo
      # metadata`, checks it with `cargo check` and formats through
      # rustfmt, and the editors spawn it without mise's PATH. A repo
      # pinning its own toolchain through mise still wins in a shell.
      packages = [
        pkgs.cargo
        pkgs.rustc
        pkgs.rustfmt

        mbx
        codelldb
      ]
      # rustc links through `cc`, which macOS has from the Command Line
      # Tools and NixOS has nowhere: without it every build fails,
      # `cargo install` and mise's cargo backend among them.
      ++ lib.optionals (!pkgs.stdenv.hostPlatform.isDarwin) [ pkgs.stdenv.cc ];
      guides = [
        72
        100
      ];
      # Four spaces, as Helix bundles.
      zed = {
        name = "Rust";
        tab_size = 4;
      };
    };

    languageServers.rust-analyzer = {
      command = "rust-analyzer";
      # A `config` table replaces Helix's bundled one rather than
      # merging into it, so its `files.watcher` is restated beside what
      # is set here. Zed watches files for the server itself.
      config = lib.recursiveUpdate (analyzerConfig "${mbx.cargoShim}" "${sysroot}") {
        files.watcher = "server";
      };
      # A wrapper that exports RUST_SRC_PATH, so the standard library
      # resolves with no rust-src component installed.
      packages = [
        pkgs.rust-analyzer
        sysrootLink
      ];
      helix.builtin = true;
      agents.extensionToLanguage.".rs" = "rust";
      # Zed's documentation spells `cargo.targetDir` as
      # `rust.analyzerTargetDir`, which rust-analyzer reads as an alias.
      # The shim's link under the profile holds on a remote host too.
      zed = {
        binary = true;
        initialization_options = analyzerConfig "${profile}/libexec/mbx/bin/cargo" "${profile}/share/rust-analyzer/sysroot";
      };
    };
  };

  # The Cargo shim, ahead of the profile's cargo, so a plain `cargo`
  # goes through mbx. A project whose mise.toml pins Rust puts mise's
  # cargo in front of it again, and bypasses mbx unless that pin sets
  # `mr_boxington = true`.
  home.sessionPath = [ (dirOf mbx.cargoShim) ];
}
