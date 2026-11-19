# The `op-broker-agents` check, the Mac's broker for galaxy: its two
# launchd agents, and the allowlist file the broker is started with
# against the references galaxy declares. `mac` and `galaxy` are the
# two system configurations. The file is built for the Mac, so no store
# path of galaxy's becomes a build input.
{
  lib,
  jq,
  runCommand,
  mac,
  galaxy,
}:
let
  macHome = mac.home-manager.users.patrick;
  galaxyHome = galaxy.home-manager.users.patrick;
  # The broker's port on the Mac, and where its forward lands on
  # galaxy, from each host's own configuration.
  brokerPort = toString macHome.my.remotes.galaxy.brokerPort;
  landing = toString galaxy.my.host.forwardPorts.op-broker;
  arguments = name: macHome.launchd.agents.${name}.config.ProgramArguments or [ ];
  # The argument that follows `flag`, or null without one.
  valueOf =
    flag: args:
    let
      index = lib.lists.findFirstIndex (arg: arg == flag) null args;
    in
    if index == null then null else builtins.elemAt args (index + 1);
  broker = arguments "op-broker-galaxy";
  forward = arguments "rex-forward-galaxy-op-broker";
in
assert lib.assertMsg (
  macHome.launchd.agents ? op-broker-galaxy
) "op-broker-agents: the Mac has no agent op-broker-galaxy";
assert lib.assertMsg (
  valueOf "--listen" broker == "127.0.0.1:${brokerPort}"
) "op-broker-agents: op-broker-galaxy does not listen on 127.0.0.1:${brokerPort}";
assert lib.assertMsg (
  valueOf "--remote" broker == "galaxy"
) "op-broker-agents: op-broker-galaxy is not galaxy's broker";
assert lib.assertMsg (
  valueOf "-R" forward == "127.0.0.1:${landing}:127.0.0.1:${brokerPort}"
) "op-broker-agents: rex-forward-galaxy-op-broker does not forward ${landing} to ${brokerPort}";
runCommand "op-broker-agents" {
  nativeBuildInputs = [ jq ];
  allowlist = valueOf "--allowlist" broker;
  expected = builtins.toJSON galaxyHome.my.onePassword.references;
  # Hands `expected` over as the file $expectedPath.
  passAsFile = [ "expected" ];
} (builtins.readFile ./check-allowlist.sh)
