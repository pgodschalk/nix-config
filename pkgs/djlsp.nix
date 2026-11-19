# django-template-lsp, the `djlsp` binary: completion, hover and
# go-to-definition in Django templates. It runs beside djls, which
# offers the same three as well as diagnostics.
#
# Packaged rather than left to Zed's extension, which fetches it with
# `uv` onto whatever Python uv picks: djlsp uses `str | None`
# annotations at import time, a syntax error before 3.10, so the server
# crashes on start under an older Python.
{
  lib,
  python3Packages,
  fetchPypi,
  substituteFile,
}:
let
  # pygls must be 1.x: upstream pins `pygls<2.0.0`, and pygls 2 has no
  # `LanguageServer` in `pygls.server`, so djlsp dies on import with
  # "cannot import name 'LanguageServer'". pygls 1.3.1 in turn pins
  # lsprotocol exactly, so the two move together.
  #
  # overrideScope rather than two independent overrides: nixpkgs' pygls
  # carries the new lsprotocol through `propagatedBuildInputs`, so
  # overriding its `dependencies` alone still fails the runtime-deps
  # check. Replacing the name inside the package set is what the pin
  # actually means.
  #
  # Both held-back packages are scoped to this application.
  pyPkgs = python3Packages.overrideScope (
    _: prev: {
      lsprotocol = prev.lsprotocol.overridePythonAttrs (_: rec {
        # Cannot move on its own: pygls 1.3.1 requires exactly this,
        # only pygls 2.x accepts a newer lsprotocol, and djlsp requires
        # `pygls<2.0.0`. All three move together, and the gate is djlsp
        # gaining pygls 2 support.
        # renovate: datasource=pypi depName=lsprotocol
        version = "2023.0.1";
        src = fetchPypi {
          pname = "lsprotocol";
          inherit version;
          hash = "sha256-zFwVEw0kA8GLc0MEM55RJC0wGKBcT30PGYrW4M0hhh0=";
        };

        # nixpkgs' lsprotocol expects the current monorepo sdist, where
        # the Python package sits under `packages/python/`. This sdist
        # is flat, so the inherited sourceRoot points at a directory
        # that does not exist.
        sourceRoot = "lsprotocol-${version}";

        doCheck = false;
      });

      pygls = prev.pygls.overridePythonAttrs (_: rec {
        # renovate: datasource=pypi depName=pygls
        version = "1.3.1";
        src = fetchPypi {
          pname = "pygls";
          inherit version;
          hash = "sha256-FA7c7voNoOmzxTNUfIkqQqfS/ZIXroSMMwxT0malUBg=";
        };
        doCheck = false;
      });
    }
  );
in
pyPkgs.buildPythonApplication rec {
  pname = "django-template-lsp";
  # renovate: datasource=pypi depName=django-template-lsp
  version = "1.3.1";
  pyproject = true;

  src = fetchPypi {
    pname = "django_template_lsp";
    inherit version;
    hash = "sha256-AmHt6XSIAe2qaG5QhVBsACPzWIBqynnIKL385iHHmRQ=";
  };

  build-system = [ pyPkgs.setuptools ];

  dependencies = [
    pyPkgs.pygls
    pyPkgs.jedi
  ];

  # Starts the real binary and requires an LSP `initialize` reply with a
  # non-empty capability set, which exercises the import graph pygls 2
  # breaks.
  #
  # `doCheck` is deliberately left alone: buildPythonPackage drops a
  # `doInstallCheck` attribute and derives it as
  # `attrs.doCheck or true`, so `doCheck = false` for the absent sdist
  # tests would turn this check off as well, silently. Nothing runs
  # pytest either way, because installCheckPhase is replaced here.
  installCheckPhase = substituteFile ./djlsp/install-check.sh {
    python = pyPkgs.python.interpreter;
    script = "${./djlsp/initialize-check.py}";
  };

  meta = {
    description = "Language server for Django templates";
    homepage = "https://github.com/fourdigits/django-template-lsp";
    license = lib.licenses.gpl3Only;
    mainProgram = "djlsp";
    platforms = lib.platforms.all;
  };
}
