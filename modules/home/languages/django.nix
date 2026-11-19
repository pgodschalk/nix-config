{
  lib,
  localPkgs,
  pkgs,
  ...
}:
{
  my.languages = {
    # Globs rather than extensions, because the file is still called
    # `.html` and a glob outranks another language's extension claim.
    # Routing these files here is what keeps oxfmt -- `html`'s
    # formatter, which reflows `{# #}` comments and splits `<tr>`/`<td>`
    # -- off a Django template.
    #
    # A bare `.j2` deliberately stays with `jinja`, which has no
    # formatter: prettier-plugin-jinja-template collapses whitespace the
    # way HTML does, which destroys an nginx conf or a systemd unit.
    htmldjango = {
      # A CLI linter for Django templates, for a pre-commit hook. In the
      # editor djls reports template errors, such as an unclosed
      # `{% for %}`, itself.
      packages = [ pkgs.djlint ];
      # Helix has no HTML-Jinja, so it gives every `.html.j2` to Django,
      # where Zed keeps those outside `templates/` apart; both editors
      # format either kind with prettier-jinja.
      fileTypes = [
        { glob = "**/templates/**/*.html"; }
        { glob = "**/templates/**/*.htm"; }
        { glob = "**/*.html.j2"; }
        { glob = "**/*.htm.j2"; }
      ];
      # Zed's HTML server takes HTML alone, so only Helix adds it here.
      servers = [
        "djls"
        "djlsp"
        {
          name = "vscode-html-language-server";
          exceptFeatures = [ "format" ];
        }
        "emmet-language-server"
      ];
      formatter.command = "prettier-jinja";
      zed = {
        name = "Django";
        fileTypes = [
          "**/templates/**/*.html"
          "**/templates/**/*.htm"
          "**/templates/**/*.html.j2"
          "**/templates/**/*.htm.j2"
        ];
        extensions = [ "django" ];
        language_servers = [
          "django-language-server"
          "django-template-lsp"
          "..."
        ];
      };
    };

    # Zed tells apart three file kinds that look alike and must not be
    # treated alike: non-HTML Jinja (Ansible's `.j2` over conf, yaml,
    # ini), HTML Jinja that is not Django, and Django's own templates.
    #
    # A template left as plain HTML is formatted by oxfmt, which reflows
    # it -- `{% extends %}` and `{% block %}` joined onto one line and
    # the body reindented, silently and at exit 0. With `{%- -%}`
    # whitespace control that stops being cosmetic. Its own language is
    # what keeps oxfmt off a file.
    #
    #   templates/page.dj.html  -> Django
    #   page.html.j2            -> HTML-Jinja
    #   vars.j2                 -> HTML-Jinja
    #   vars.yml.j2             -> Jinja2, from the list below
    #
    # The Ansible extension's Jinja2 language does not load: its
    # highlights query names a node type the pinned grammar lacks, so a
    # file routed there opens as Unknown. That still keeps oxfmt away,
    # and these files start highlighting the day it is fixed.
    #
    # An enumeration rather than `**/*.j2`, because a pattern claiming
    # every `.j2` also claims `page.html.j2`, and where two extension
    # languages match, Zed takes the one whose name sorts later. A bare
    # `vars.j2` is the one case this cannot reach, being
    # indistinguishable from `page.html.j2` by glob.
    #
    # An extension missing from the list is benign: that file gets
    # HTML-Jinja rather than Unknown.
    html-jinja = {
      formatter.command = "prettier-jinja";
      helix.enable = false;
      zed = {
        name = "HTML-Jinja";
        fileTypes = [
          "jinja"
          "jinja2"
        ];
        extensions = [ "html-jinja" ];
      };
    };
    jinja.zed = {
      name = "Jinja2";
      fileTypes = [
        "**/*.conf.j2"
        "**/*.cfg.j2"
        "**/*.ini.j2"
        "**/*.yml.j2"
        "**/*.yaml.j2"
        "**/*.json.j2"
        "**/*.toml.j2"
        "**/*.sh.j2"
        "**/*.bash.j2"
        "**/*.service.j2"
        "**/*.timer.j2"
        "**/*.socket.j2"
        "**/*.txt.j2"
        "**/*.env.j2"
        "**/*.repo.j2"
        "**/*.list.j2"
        "**/*.sql.j2"
        "**/*.properties.j2"
        "**/*.xml.j2"
        "**/*.tpl.j2"
      ];
    };
  };

  my.languageServers = {
    djls = {
      command = "djls";
      args = [ "serve" ];
      # A system with no wheel gets no server rather than a broken one.
      packages = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) [
        localPkgs.django-language-server
      ];
      zed = {
        name = "django-language-server";
        binary = true;
      };
    };
    djlsp = {
      command = "djlsp";
      packages = [ localPkgs.djlsp ];
      helix.builtin = true;
      zed = {
        name = "django-template-lsp";
        binary = true;
      };
    };
  };
}
