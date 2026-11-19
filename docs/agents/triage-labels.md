# Triage Labels

The skills speak in terms of five canonical triage roles. This file maps those
roles to the actual label strings used in this repo's issue tracker.

| Role              | Tracker label     | Meaning                          |
| ----------------- | ----------------- | -------------------------------- |
| `needs-triage`    | `needs-triage`    | Maintainer needs to evaluate it  |
| `needs-info`      | `needs-info`      | Waiting on the reporter          |
| `ready-for-agent` | `ready-for-agent` | Fully specified for an AFK agent |
| `ready-for-human` | `ready-for-human` | Requires human implementation    |
| `wontfix`         | `wontfix`         | Will not be actioned             |

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the
corresponding label string from this table.

A label renamed here is renamed in `.github/labels.yml` too, which declares the
tracker's labels.
