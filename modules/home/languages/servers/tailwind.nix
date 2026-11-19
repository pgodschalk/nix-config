{ pkgs, ... }:
let
  settings = {
    includeLanguages = {
      astro = "html";
      svelte = "html";
    };
    # `class="…"` in either quoting serves Astro and Svelte;
    # `class:list` is Astro's; the `class:name` directive and a
    # `class:` key in an object literal are Svelte's.
    experimental.classRegex = [
      "class=\"([^\"]*)\""
      "class='([^']*)'"
      "class:list=\"{([^}]*)}\""
      "class:list='{([^}]*)}'"
      "class:\\s*([^\\s{]+)"
      "\\{\\s*class:\\s*\"([^\"]*)\""
      "\\{\\s*class:\\s*'([^']*)'"
    ];
  };
in
{
  # Both editors give it CSS, HTML, JavaScript, TypeScript, Astro and
  # Svelte, as Zed's extension does; it does nothing in a project
  # without Tailwind.
  my.languageServers.tailwindcss-ls = {
    command = "tailwindcss-language-server";
    args = [ "--stdio" ];
    # Under `tailwindCSS`: the server asks for that section, and Helix
    # answers by walking `config` along its path. Zed takes the
    # section's contents.
    config.tailwindCSS = settings;
    packages = [ pkgs.tailwindcss-language-server ];
    helix.builtin = true;
    zed = {
      name = "tailwindcss-language-server";
      inherit settings;
    };
  };
}
