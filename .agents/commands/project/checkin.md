---
description: Ask every worker session in this feature for a status check at once, then roll up the replies
argument-hint: [tickets]
allowed-tools: Skill, Read, Edit, Bash, ListAgents, SendMessage, ToolSearch
---

Use the `feature-orchestrator` skill's Check-in section to ask this feature's worker sessions for their status. Limit to these tickets, if any: $ARGUMENTS
