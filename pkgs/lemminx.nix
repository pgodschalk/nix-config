# lemminx on a Java 25 runtime: nixpkgs' starts it on Java 21, whose
# TLS offers no ML-KEM when it fetches a schema. The jar is nixpkgs'
# own, so nothing is rebuilt but the runtime jlink makes.
{
  buildPackages,
  jdk25_headless,
  jre_minimal,
  lemminx,
  makeWrapper,
  runCommand,
}:
let
  # nixpkgs' lemminx takes these modules.
  jre = jre_minimal.override {
    jdk = jdk25_headless;
    jdkOnBuild = buildPackages.jdk25_headless;
    modules = [
      "java.base"
      "java.logging"
      "java.xml"
      "jdk.crypto.ec"
    ];
  };
in
runCommand "lemminx-${lemminx.version}" {
  inherit (lemminx) version meta;
  nativeBuildInputs = [ makeWrapper ];
  # Read by wrap.sh.
  java = "${jre}/bin/java";
  jar = "${lemminx}/share/org.eclipse.lemminx-uber.jar";
} (builtins.readFile ./lemminx/wrap.sh)
