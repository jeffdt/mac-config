Plan <TICKET>: <ticket URL>

Read the ticket from scratch: its description, comments, agent notes and linked tickets. Work out the scope and your own implementation plan from it, then show Jeff the plan and stop for his approval before writing code. Nothing below describes the ticket. It's project context that the ticket doesn't contain.

- Base: <branch>. <Blockers and their state; if this builds on an unmerged PR, say to build against it and rebase once it merges.>
- <Sibling sessions open on tickets that touch the same files, with their PRs; expect to coordinate.>
- <Environment limits: what can't be exercised where, and how to validate instead.>
- <Project rules every worker must follow, from the project's AGENTS.local.md (for example a test convention and what each debrief must say about it).>
- <Employer PR pipeline bullets from ~/.agents/local/references/feature-orchestrator.md, if any.>
- When Jeff decides something in this window, send the orchestrator one line: `DECISION: <what Jeff decided>`.
- The project map is at <paths>.

At each milestone (plan done, PR up, PR ready for review), debrief with `/handoff:debrief --target <orchestrator session name>`.
