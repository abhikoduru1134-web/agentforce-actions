# Agentforce Actions — Stale Opportunity Finder

Sanitized Agentforce portfolio code: an Apex invocable action (plus Flow design) that surfaces stale opportunities from natural-language requests so reps can re-engage without manual list-view archaeology. All data is synthetic. No client prompts, topics, or org data are included.

## Problem
Reps ask "show me old deals I should chase" in plain language, but answering requires filters (stage, inactivity window, ownership) that are tedious to rebuild in list views. The agent should interpret the request, call deterministic Apex/Flow logic, and return a short, actionable list — never invent opportunities or act without confirmation.

## Architecture
```
User (natural language) → Agentforce Topic + Instructions → Flow Action → Apex Invocable (StaleOpportunityAction) → SOQL (USER_MODE) → Results → Agent response + confirm-before-clone step
```
- **StaleOpportunityAction** (`@InvocableMethod`) — inputs: `minDaysInactive` (default 90), `maxResults` (default 10, capped at 50). Queries open Opportunities not modified within the window, ordered by Amount desc. Returns Id/Name/Account/Amount/DaysInactive for the agent to present.
- **Flow design** (`flows/Stale_Opportunity_Flow.flow-meta.xml`) — autolaunched flow wrapper so the action can be exposed as an Agent Action with input/output mapping and a confirmation screen before any clone/re-engage step.
- **Topic & instructions** (below) — scope the agent to *finding* stale deals; cloning/reassigning requires explicit user confirmation in a separate step.

## Topic, instructions & guardrails (setup notes)
Create in Agentforce Builder (names illustrative — adapt to your org):
- **Topic:** `Stale_Opportunity_Review` — "Find open opportunities with no recent activity so reps can re-engage."
- **Instructions (essence):** Only search opportunities the user can access. Default inactivity window is 90 days ("older than three months") unless the user states another window. Return at most 10 results with name, account, amount, and days inactive. Never create, clone, close, or reassign records without explicit confirmation. If no matches, say so plainly — do not invent records.
- **Guardrails:** Apex enforces `WITH USER_MODE` (sharing/FLS), caps results, validates inputs (days 7–730, results 1–50). The agent has no delete/close action in this portfolio version. Log action inputs/outputs for audit in production (custom object or Event Monitoring — not included here).

## Decisions
- **Deterministic Apex behind the agent:** the LLM interprets intent; Apex decides facts. SOQL results are ground truth — the agent summarizes, never hallucinates pipeline.
- **Invocable + Flow wrapper:** Apex is unit-testable; Flow gives admins an inspectable action surface for Agentforce without code changes.
- **Confirm-before-act:** finding is read-only and safe to automate; cloning is a write and stays human-approved (pair with the Queueable clone pattern in `apex-integration-patterns`).

## How to deploy
```bash
sf project deploy start --source-dir force-app --target-org <your-sandbox>
# Then in Agentforce Builder: create Topic, add the Flow as an Agent Action, paste instructions above, test in Preview.
```

## Test notes
```bash
sf apex run test --target-org <your-sandbox> --code-coverage --result-format human
```
Tests cover: stale vs fresh filtering (synthetic Opportunities with backdated `LastModifiedDate` via `Test.setCreatedDate` patterns / direct field control in test context), input validation, result capping. Agent Preview testing (manual): try "show stale deals older than 3 months", "top 5 inactive opps", and an out-of-scope request ("delete old opps") — the last must be refused by instructions (no such action exists).

## Resume pattern shown (genericized)
GenAI Agentforce agent (topic + instructions + custom Flow action) surfacing "No Buy" opportunities older than three months for clone-and-re-engage. Stage names, prompts, and business rules have been genericized to "stale/open" with a configurable window.
