# gitlab-mcp-headers: the headersHelper for GitLab's MCP servers, built
# only once its tests pass on a copy wired to a stand-in secret cache.
{
  lib,
  formats,
  nushell,
  # The host's `my.secretCache.package`.
  secretCache,
  nuLauncher,
  nuRunCommand,
}:
let
  # The tools agents are shown, in GitLab's order. headers.nu reads
  # the file by its extension.
  tools = (formats.json { }).generate "tools.json" [
    "get_mcp_server_version"
    "get_project"
    "get_user"
    "get_group"
    "list_groups"
    "list_projects"
    "list_project_members"
    "list_todos"
    "list_user_events"
    "list_milestones"
    "search"
    "search_labels"
    "semantic_search"
    "save_note"
    "get_merge_request"
    "list_merge_requests"
    "save_merge_request"
    "save_merge_request_review"
    "get_work_item"
    "get_work_item_types"
    "get_saved_view_work_items"
    "list_work_item_saved_views"
    "list_work_items"
    "save_work_item"
    "link_work_items"
    "list_branches"
    "get_repository_file"
    "list_repository_tree"
    "get_commit"
    "list_commits"
    "list_releases"
    "list_tags"
    "get_pipeline"
    "get_job"
    "get_artifact_file"
    "list_pipelines"
    "list_pipeline_schedules"
    "list_wiki_pages"
    "get_wiki_page"
  ];

  launcher =
    name: cache:
    nuLauncher {
      inherit name;
      script = ./gitlab-mcp-headers/headers.nu;
      runtimeEnv = {
        GITLAB_MCP_HEADERS_SECRET_CACHE = cache;
        GITLAB_MCP_HEADERS_TOOLS = tools;
      };
    };
  # Behind the launcher, as the real secret-cache is.
  standIn = nuLauncher {
    name = "secret-cache";
    script = ./gitlab-mcp-headers/stand-in-cache.nu;
  };
in
nuRunCommand "gitlab-mcp-headers" {
  nu = lib.getExe nushell;
  helper = lib.getExe (launcher "gitlab-mcp-headers" (lib.getExe secretCache));
  testHelper = lib.getExe (launcher "gitlab-mcp-headers-test" (lib.getExe standIn));
  tests = ./gitlab-mcp-headers/test.nu;
  meta.mainProgram = "gitlab-mcp-headers";
} ./gitlab-mcp-headers/build.nu
