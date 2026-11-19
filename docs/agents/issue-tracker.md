# Issue tracker: GitHub

Issues and specs for this repo live as GitHub issues on `pgodschalk/nix-config`.
Every operation goes through the `github` MCP server's tools, each called with
`owner: pgodschalk` and `repo: nix-config`. Where the server has no tool for an
operation, the entry names a `gh` command instead; run it through the `fnox-gh`
MCP server's `exec`, where `gh` holds a token and infers the repo from the
checkout.

## Conventions

- **Create an issue**: `issue_write` with `method: create`.
- **Read an issue**: `issue_read` with `method: get` for the title, body, state,
  labels and assignees, and `method: get_comments` for the comments.
- **List issues**: `list_issues`, filtered by `state` and `labels`. Name the
  `fields` you need: full bodies make the result large.
- **Make an issue a sub-issue of a parent**: create it with
  `parent_issue_number` set on `issue_write`. Attach an issue that already
  exists with `gh issue edit <parent> --add-sub-issue <child>`, since
  `sub_issue_write` takes the child's database id, which `issue_read` does not
  return.
- **Blocking**: GitHub's **native issue dependencies**, the canonical,
  UI-visible representation. Add an edge with `issue_dependency_write`:
  `method: add`, `type: blocked_by`, `issue_number` the blocked ticket and
  `related_issue_number` its blocker, both plain issue numbers. A ticket is
  unblocked when every blocker is closed.
- **Count open blockers**: `issue_dependency_read` with `method: get_blocked_by`
  lists each blocker with its `state`. Count the open ones; zero means
  startable.
- **Comment on an issue**: `add_issue_comment`.
- **Apply / remove labels**: `issue_write` with `method: update` and `labels`,
  which **replaces the whole set**. Send the labels `issue_read` returns, with
  the change applied.
- **Close**: post the explanation with `add_issue_comment`, then `issue_write`
  with `method: update`, `state: closed` and a `state_reason`: `completed`,
  `not_planned`, or `duplicate` together with `duplicate_of`.

File issues only into this repo, whichever repo a skill came from.

## Labels

`.github/labels.yml` declares every label, and `.github/workflows/labels.yml`
syncs the tracker to it whenever the file changes on `main`, deleting any label
the file leaves out. A label the tracker needs is an entry in that file.

## Pull requests as a triage surface

**PRs as a request surface: no.** _(Set to `yes` if this repo treats external
PRs as feature requests; `/triage` reads this flag.)_

When set to `yes`, PRs run through the same labels and states as issues:

- **Read a PR**: `pull_request_read` with `method: get`, then `get_comments`,
  and `get_diff` for the diff.
- **List external PRs for triage**: `search_pull_requests` with the query
  `is:open` and `author_association` among its `fields`. The external ones carry
  an association other than `OWNER`, `MEMBER` or `COLLABORATOR`.
- **Comment / label / close**: `add_issue_comment` takes a PR's number as it
  takes an issue's, and `update_pull_request` with `state: closed` closes one.
  Label with `gh pr edit <number> --add-label <label>` or
  `--remove-label <label>`, which `update_pull_request` cannot do.

GitHub shares one number space across issues and PRs, so a bare `#42` may be
either: try `pull_request_read` first and fall back to `issue_read`.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Read it as in **Read an issue** above.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as
tickets.

- **Map**: a single issue labelled `wayfinder:map`, holding the Notes /
  Decisions-so-far / Fog body.
- **Child ticket**: a sub-issue of the map (see **Make an issue a sub-issue of a
  parent**), labelled `wayfinder:<type>`
  (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is
  assigned to the driving dev.
- **Blocking**: see **Blocking** under Conventions.
- **Frontier query**: list the map's children with `issue_read` and
  `method: get_sub_issues`, keep the open ones, and drop any with an open
  blocker (see **Count open blockers**) or an assignee; first in map order wins.
- **Claim**: `issue_write` with `method: update` and `assignees` set to the
  login `get_me` returns, the session's first write.
- **Resolve**: `add_issue_comment` with the answer, then close the ticket as in
  **Close**, then append a context pointer (gist + link) to the map's
  Decisions-so-far.
