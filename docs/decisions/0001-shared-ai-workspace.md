# 0001: Share this repository between ChatGPT and Claude

- **Date:** 2026-12-24
- **Status:** Approved by the owner

## Decision

GitHub is the shared workspace. Tasks are issues, work arrives as pull requests, the other agent reviews, and only the
owner merges. The rules live in `AGENTS.md`, and `CLAUDE.md` imports it.

## Why

- Issues avoid the merge conflicts that a shared task file would cause.
- One rules file cannot drift into two versions.
- Ordinary ChatGPT chat can only read GitHub, so ChatGPT's code changes go through Codex.

## Not chosen

- A bot or chat bridge between the agents, or automatic merging: extra keys, cost and risk before the basic process is tried.
- A required number of approvals: GitHub does not let authors approve their own pull requests, so the owner could be
  locked out of work opened under their account.
