---
name: adr
description: Write, raise, or change Architecture Decision Records (ADRs). Use when proposing a decision record, superseding one, or editing an ADR file.
---

# Architecture Decision Records

- Process: follow the repo's ADR rules if present (e.g., `docs/adrs/README.md`).
- Separate MR: raise each ADR in its own MR, apart from implementation MRs. Use the `adr.md` MR template when the template lookup finds one.
- Immutability: never edit a merged ADR to match later code. Record small changes as code comments, and supersede the ADR with a new one when the decision changes. Only typo and link fixes are allowed.
- A `Proposed` ADR may change freely on its own MR branch.
