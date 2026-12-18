# ADR-0025 - Project skill selection

Accepted for local implementation and validation.

Head Ants selects optional skill instructions in the current turn. Keep a short list of likely candidates in existing project context and reuse native metadata and Smart Routing tables. Require a task match before opening an optional body. The shortlist is advisory and survives session resume through the existing handoff.

Keep mandatory instructions and orchestration under the existing rules. Installation remains governed by the component catalog and manifest. Native discovery still controls which descriptions the host supplies to the agent.
