# The table of the repository's format task (.mise/tasks/format), which
# it reads from the committed .mise/formatters.json: the language of a
# file and the command line that formats each language, chosen as Zed
# chooses its formatter. The formatters check compares that file with
# this option, and `mise run generate:formatters` rewrites it.
{ config, lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (config.my) languageFiles languageServers languages;

  zedLanguages = config.my.zed.languageSettings.languages;
  builtinServers = lib.listToAttrs (
    map (
      lang: lib.nameValuePair lang.name (lang.language-servers or [ ])
    ) config.my.helix.builtinLanguages.language
  );
  byZedId = lib.mapAttrs' (_: server: lib.nameValuePair server.zed.name server) languageServers;

  pathMark = "{path}";

  # A store path the editors are given, as its path in the checkout.
  inRepository = builtins.replaceStrings (lib.attrValues config.my.formatTask.repositoryPaths) (
    lib.attrNames config.my.formatTask.repositoryPaths
  );

  commandLine =
    {
      command,
      args,
      successCodes ? [ 0 ],
      declinedMessage ? null,
    }:
    {
      inherit command successCodes;
      args = map inRepository (if lib.isFunction args then args pathMark else args);
    }
    // lib.optionalAttrs (declinedMessage != null) { declined = declinedMessage; };

  serverName = ref: if lib.isString ref then ref else ref.name;

  # A registry reference names what it leaves to another server in
  # exceptFeatures, one of Helix's in except-features or only-features.
  formats =
    ref:
    lib.isString ref
    ||
      !(lib.elem "format" (ref.exceptFeatures or ref.except-features or [ ]))
      && lib.elem "format" (ref.only-features or [ "format" ]);

  # The first of a language's servers, or Helix's where it names none,
  # with a command line that formats as it does.
  fromServers =
    name: lang:
    let
      refs = if lang.servers != null then lang.servers else builtinServers.${name} or [ ];
      formatting = lib.filter (
        ref: formats ref && (languageServers.${serverName ref}.formatCommand or null) != null
      ) refs;
    in
    if formatting == [ ] then
      null
    else
      commandLine languageServers.${serverName (lib.head formatting)}.formatCommand;

  # Zed's `formatter`: an external command, or a language server by
  # its Zed id. Any other kind formats nothing here.
  fromZed =
    formatter:
    let
      first = if lib.isList formatter then lib.head formatter else formatter;
      server = byZedId.${first.language_server.name or ""} or null;
    in
    if first ? external then
      commandLine {
        inherit (first.external) command;
        args = map (builtins.replaceStrings [ "{buffer_path}" ] [ pathMark ]) (
          first.external.arguments or [ ]
        );
      }
    else if server != null && server.formatCommand != null then
      commandLine server.formatCommand
    else
      null;

  # A language Zed has formats with Zed's formatter, or as Zed does
  # without one, through its servers; any other with the editors'
  # shared formatter or, without one, through its servers. One the
  # editors do not format on saving is left as it is.
  formatterOf =
    name: lang:
    let
      zed = zedLanguages.${lib.head lang.zed.name} or { };
    in
    if !lang.formatOnSave then
      null
    else if lang.zed.name != [ ] then
      if zed ? formatter then fromZed zed.formatter else fromServers name lang
    else if lang.formatter != null then
      commandLine lang.formatter
    else
      fromServers name lang;

  formatters = lib.filterAttrs (_: value: value != null) (lib.mapAttrs formatterOf languages);

  # A language with neither a formatter nor a name in Zed leaves its
  # files to the language Zed gives them.
  claiming = lib.filterAttrs (name: lang: formatters ? ${name} || lang.zed.name != [ ]) languages;

  # A glob as a regular expression over the path from the root, with a
  # leading slash. As in Helix, one that starts with neither `/` nor
  # `*/` matches in any directory and `**` crosses slashes; unlike
  # Helix, a `*` stops at a slash.
  globRegex =
    glob:
    let
      chars = lib.stringToCharacters (
        if lib.hasPrefix "/" glob || lib.hasPrefix "*/" glob then glob else "*/" + glob
      );
      count = lib.length chars;
      at = i: if i < count then lib.elemAt chars i else "";
      special = lib.stringToCharacters ".+()|^$\\";
      # Copies a bracket expression through its closing bracket.
      bracket =
        i: acc:
        if at i == "]" || i >= count then
          {
            next = i + 1;
            out = acc + "]";
          }
        else
          bracket (i + 1) (acc + (if at i == "\\" then "\\\\" else at i));
      go =
        i: braces: acc:
        let
          c = at i;
        in
        if i >= count then
          acc
        else if i == 0 && c == "*" && at 1 == "/" then
          go 2 braces ".*/"
        else if c == "*" && at (i + 1) == "*" && at (i + 2) == "/" then
          go (i + 3) braces (acc + "(.*/)?")
        else if c == "*" && at (i + 1) == "*" then
          go (i + 2) braces (acc + ".*")
        else if c == "*" then
          go (i + 1) braces (acc + "[^/]*")
        else if c == "?" then
          go (i + 1) braces (acc + "[^/]")
        else if c == "[" then
          let
            negated = at (i + 1) == "!";
            closed = bracket (if negated then i + 2 else i + 1) (if negated then "[^" else "[");
          in
          go closed.next braces (acc + closed.out)
        else if c == "{" then
          go (i + 1) (braces + 1) (acc + "(")
        else if c == "}" && braces > 0 then
          go (i + 1) (braces - 1) (acc + ")")
        else if c == "," && braces > 0 then
          go (i + 1) braces (acc + "|")
        else if lib.elem c special then
          go (i + 1) braces (acc + "\\" + c)
        else
          go (i + 1) braces (acc + c);
    in
    "^${go 0 0 ""}$";

  isGlob = entry: !lib.isString entry || builtins.match ".*[][*?{}/].*" entry != null;
  globOf = entry: if lib.isString entry then entry else entry.glob;

  # The tool that writes a lockfile owns its layout, so no language
  # claims one: a `.lock` entry is dropped, and a lockfile whose name
  # ends in another language's extension takes `lockfile`, which has no
  # formatter.
  isLockfile = entry: lib.hasSuffix ".lock" (globOf entry);
  lockfileNames = [
    "bun.lockb"
    "go.sum"
    "npm-shrinkwrap.json"
    "package-lock.json"
    "packages.lock.json"
    "Package.resolved"
    "pnpm-lock.yaml"
  ];

  # Each language's files, Zed's own first: Zed's file types take a
  # file from the language its extension gives it.
  entries = lib.filter (e: !isLockfile e.entry) (
    lib.concatLists (
      lib.mapAttrsToList (
        name: lang:
        map (entry: {
          inherit entry name;
          zed = true;
        }) lang.zed.fileTypes
        ++ map (entry: {
          inherit entry name;
          zed = false;
        }) languageFiles.${name}
      ) claiming
    )
  );

  formatterName = name: if formatters ? ${name} then builtins.toJSON formatters.${name} else "none";

  # The globs, longest first, as Helix tries them.
  patterns =
    let
      globs = lib.unique (
        map (e: {
          glob = globOf e.entry;
          language = e.name;
        }) (lib.filter (e: isGlob e.entry) entries)
      );
      longestFirst = lib.sort (
        a: b:
        let
          la = lib.stringLength a.glob;
          lb = lib.stringLength b.glob;
        in
        if la != lb then
          la > lb
        else if a.glob != b.glob then
          a.glob < b.glob
        else
          a.language < b.language
      ) globs;
      clashes = lib.filter (
        group: lib.length (lib.unique (map (g: formatterName g.language) group)) > 1
      ) (lib.attrValues (lib.groupBy (g: g.glob) globs));
    in
    lib.throwIf (clashes != [ ])
      "format-task: a glob given to languages that format differently: ${
        lib.concatMapStringsSep "; " (
          group: "${(lib.head group).glob}: ${toString (map (g: g.language) group)}"
        ) clashes
      }"
      (
        map (g: {
          pattern = globRegex g.glob;
          inherit (g) language;
        }) longestFirst
      );

  # A file's whole name or extension, Zed's file types over Helix's. A
  # key whose language has no formatter is kept only where another
  # language claims it too, so that it still leaves the file alone.
  files =
    let
      keysOf =
        fromZed:
        lib.groupBy (e: e.key) (
          map (e: {
            key = e.entry;
            language = e.name;
          }) (lib.filter (e: e.zed == fromZed && !isGlob e.entry) entries)
        );
      pick =
        tier: key: group:
        let
          languagesOf = lib.unique (map (g: g.language) group);
        in
        lib.throwIf (lib.length (lib.unique (map formatterName languagesOf)) > 1) (
          "format-task: ${tier} ${key} is given to languages that format "
          + "differently: ${toString languagesOf}"
        ) (lib.head (lib.sort (a: b: a < b) languagesOf));
      helix = lib.mapAttrs (pick "Helix's file type") (keysOf false);
      zed = lib.mapAttrs (pick "Zed's file type") (keysOf true);
      claimed = helix // zed;
      claimants = lib.groupBy (e: e.entry) (lib.filter (e: !isGlob e.entry) entries);
      shadows = key: lib.length (lib.unique (map (e: e.name) claimants.${key})) > 1;
    in
    lib.filterAttrs (key: language: formatters ? ${language} || shadows key) claimed
    // lib.genAttrs lockfileNames (_: "lockfile");

  # A script's language by the interpreter its shebang names, for a
  # file its path gives none: the shebangs of Helix's own
  # languages.toml, for each language the table formats.
  interpreters =
    let
      named = lib.concatMap (
        lang:
        map (interpreter: {
          inherit interpreter;
          language = lang.name;
        }) (lang.shebangs or [ ])
      ) (lib.filter (lang: formatters ? ${lang.name}) config.my.helix.builtinLanguages.language);
      pick =
        interpreter: group:
        let
          languagesOf = lib.unique (map (g: g.language) group);
        in
        lib.throwIf (lib.length (lib.unique (map formatterName languagesOf)) > 1) (
          "format-task: the interpreter ${interpreter} is given to languages that "
          + "format differently: ${toString languagesOf}"
        ) (lib.head (lib.sort (a: b: a < b) languagesOf));
    in
    lib.mapAttrs pick (lib.groupBy (g: g.interpreter) named);

  table = {
    inherit
      formatters
      patterns
      files
      interpreters
      ;
  };
in
{
  options.my.formatTask = {
    repositoryPaths = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = ''
        Paths in the checkout, which the format task runs from, each
        with the store path a formatter is given in its place.
      '';
    };

    table = mkOption {
      type = types.raw;
      readOnly = true;
      default = lib.throwIf (lib.hasInfix builtins.storeDir (
        builtins.toJSON table
      )) "format-task: the table names a store path, which only this host has" table;
      description = ''
        The format task's table: `formatters`, each language's command
        line, its arguments with `{path}` for the file's path from the
        root, the exit codes that mean success and what it prints when
        it declines a file; `patterns`, regular
        expressions over the path from the root with a leading slash,
        tried in order; `files`, the language of a whole file name or
        else of an extension; and `interpreters`, the language of a
        file none of those gives one, by the interpreter its shebang
        names as Helix reads it. A language with no formatter leaves
        its files as they are.
      '';
    };
  };
}
