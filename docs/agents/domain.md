# Domain Docs

How the engineering skills consume this repo's domain documentation when
exploring the codebase.

## Before exploring, read these

- **`GLOSSARY.md`** at the repo root.
- **`docs/adr/`**: the ADRs that touch the area you're about to work in.

Where either does not exist, **proceed silently**: carry on without flagging its
absence or proposing to create it. The `/domain-modeling` skill (reached via
`/grill-with-docs` and `/improve-codebase-architecture`) creates them lazily,
when a term or decision actually gets resolved.

## File structure

Single-context: one glossary and one ADR directory serve the whole repo.

```text
/
├── GLOSSARY.md
└── docs/adr/
    ├── 0001-<slug>.md
    └── 0002-<slug>.md
```

## Use the glossary's vocabulary

When your output names a domain concept (in an issue title, a refactor proposal,
a hypothesis, a test name), use the term as `GLOSSARY.md` defines it, in place
of any synonym its `_Avoid_` line lists.

If the concept you need isn't in the glossary yet, that's a signal: either
you're inventing language the project doesn't use (reconsider) or there's a real
gap (note it for `/domain-modeling`).

## Flag ADR conflicts

If your output contradicts an existing ADR, surface it explicitly rather than
silently overriding:

> _Contradicts ADR-0007 (its title), but worth reopening because…_
