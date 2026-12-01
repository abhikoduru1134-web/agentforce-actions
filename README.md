# Agentforce Actions — Stale Opportunity Finder

![Salesforce DX](https://img.shields.io/badge/Salesforce%20DX-00A1E0?logo=salesforce&logoColor=white) ![Agentforce](https://img.shields.io/badge/Agentforce-0176D3) ![Apex](https://img.shields.io/badge/Apex-0176D3) ![Tests: 1 class, 2 methods](https://img.shields.io/badge/tests-1%20class%20%7C%202%20methods-success)

[![Deploy to Salesforce](https://raw.githubusercontent.com/afawcett/githubsfdeploy/master/deploy.png)](https://githubsfdeploy.herokuapp.com/?owner=abhikoduru1134-web&repo=agentforce-actions)

An Agentforce action (Apex invocable + Flow) that surfaces stale opportunities from a plain-language request, so reps can re-engage without digging through list views.

## Problem
Reps ask "show me old deals I should chase" in plain language, but answering requires filters (stage, inactivity window, ownership) that are tedious to rebuild in list views. The agent should interpret the request, call deterministic Apex/Flow logic, and return a short, actionable list — never invent opportunities or act without confirmation.

## Architecture
```
User (natural language) → Agentforce Topic + Instructions → Flow Action → Apex Invocable (StaleOpportunityAction) → SOQL (USER_MODE) → Results → Agent response + confirm-before-clone step
```
- **StaleOpportunityAction** (`@InvocableMethod`) — inputs: `minDaysInactive` (default 90), `maxResults` (default 10, capped at 50). Queries open Opportunities not modified within the window, ordered by Amount desc. Returns Id/Name/Account/Amount/DaysInactive for the agent to present.
- **Flow design** (`flows/Stale_Opportunity_Flow.flow-meta.xml`) — autolaunched flow wrapper so the action can be exposed as an Agent Action with input/output mapping and a confirmation screen before any clone/re-engage step.
- **Topic & instructions** (below) — scope the agent to *finding* stale deals; cloning/reassigning requires explicit user confirmation in a separate step.

```mermaid
flowchart TD
    A[Rep asks in plain language] --> B[Agentforce topic]
    B --> C[Stale Opportunity Flow]
    C --> D[StaleOpportunityAction]
    D --> E[Open Opportunities query]
    E --> F[Short list for the rep]
    F --> G{Confirm before any change}
```

## Topic, instructions & guardrails (setup notes)
Create in Agentforce Builder (names illustrative — adapt to your org):
- **Topic:** `Stale_Opportunity_Review` — "Find open opportunities with no recent activity so reps can re-engage."
- **Instructions (essence):** Only search opportunities the user can access. Default inactivity window is 90 days ("older than three months") unless the user states another window. Return at most 10 results with name, account, amount, and days inactive. Never create, clone, close, or reassign records without explicit confirmation. If no matches, say so plainly — do not invent records.
- **Guardrails:** Apex enforces `WITH USER_MODE` (sharing/FLS), caps results, validates inputs (days 7–730, results 1–50). The agent has no delete/close action in this version. Log action inputs/outputs for audit in production (custom object or Event Monitoring — not included here).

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
Tests cover: stale vs fresh filtering (sample Opportunities with backdated `LastModifiedDate` via `Test.setCreatedDate` patterns / direct field control in test context), input validation, result capping. Agent Preview testing (manual): try "show stale deals older than 3 months", "top 5 inactive opps", and an out-of-scope request ("delete old opps") — the last must be refused by instructions (no such action exists).

