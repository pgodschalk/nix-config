# Claude Code over ACP, the external agent Zed starts on either host.
# It is Claude Code, so it reads its MCP servers, skills and hooks from
# Claude Code's own settings, and takes only the agent environment from
# Zed.
{ config, pkgs, ... }:
let
  # The `claude` that picks the account by repository
  # (agents/clauth.nix).
  claudeAgentAcp = pkgs.claude-agent-acp.override {
    claude-code = config.my.clauth.claude;
  };
in
{
  # `type` is required: agent_servers is an internally tagged enum, and
  # an entry without it fails to deserialise, which takes the whole
  # settings section with it silently.
  my.agentHarnesses.claude-acp.zed.agentServer = {
    type = "custom";
    command = "${claudeAgentAcp}/bin/claude-agent-acp";
  };
}
