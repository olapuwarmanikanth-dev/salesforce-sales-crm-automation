# Salesforce Sales CRM Automation

A Salesforce DX project that takes a lead from capture to customer onboarding:

**lead capture → rule-based routing → qualification → conversion (with Account/Contact dedupe) → stage follow-ups and notifications → onboarding checklist on Closed Won → nightly rep KPIs**

It is built from declarative tools (flows, validation rules, custom metadata, permission sets) with Apex where code is the better tool: ordered routing, conversion, callouts and aggregates. A Lightning Web Component gives reps one screen to search, filter, preview and convert.

> Portfolio project. All sample data is fictional. No certification or production deployment is claimed.

## Verification status

| What | Status |
|---|---|
| LWC Jest (12 tests), ESLint, Prettier | ✅ pass locally and in CI |
| Apex syntax (18 classes, 1 trigger, 2 scripts) | ✅ parsed with `@apexdevtools/apex-parser`. This is a **syntax** check, not compilation |
| Metadata structure (5 package directories) | ✅ `sf project convert source` succeeds; all 126 metadata XML files in the 5 package directories are well-formed at API 67.0 (`npm run check:xml`) |
| PMD Apex static analysis | runs in CI |
| Deploy to a Developer Edition org (2026-12-17) | ✅ all 5 package directories deployed: 107 app components, integration metadata, 5 reports + dashboard; flows active |
| Apex compilation and tests in the org | ✅ **48/48 tests pass**, org-wide coverage **95%** (test run `707fj00001V4wmk`) |
| Fictional sample data + lead-to-onboarding walkthrough | ✅ loaded; routing to queues, follow-up tasks, conversion (qualification copied), Closed Won → 5-step onboarding checklist, KPI batch, all checked by SOQL |
| Reports with data | ✅ all 5 run through the Reports API; pipeline $85,000 over 3 open deals matches the sample |
| Screenshots of the running org | ✅ [docs/screenshots](docs/screenshots) (taken with headless Chromium on the fictional data) |
| Page layouts | ✅ added after the screenshots showed the custom fields and onboarding items were not on any layout |

## Screenshots

| | |
|---|---|
| ![Sales workspace](docs/screenshots/01-sales-workspace.png) | ![Sales Overview dashboard](docs/screenshots/02-sales-overview-dashboard.png) |
| ![Lead qualification fields](docs/screenshots/04-lead-qualification.png) | ![Won deal with onboarding checklist](docs/screenshots/05-won-deal.png) |
| ![Onboarding checklist items](docs/screenshots/06-onboarding-checklist.png) | ![Open pipeline report](docs/screenshots/03-pipeline-report.png) |

## What's inside

| Area | Highlights |
|---|---|
| **Data model** | Lead qualification fields (`Budget_Range__c`, `Need__c`, `Qualification_Status__c`), Opportunity `Loss_Reason__c` / `Next_Step_Due__c`, Product2 as service catalog, `Onboarding_Checklist__c` → `Onboarding_Item__c` (master-detail with roll-ups), `Sales_Activity_KPI__c`. See the [data dictionary](docs/data-dictionary.md) |
| **Config, not code** | `Lead_Routing_Rule__mdt` (source/industry → queue), `Stage_Follow_Up_Rule__mdt` (stage → task subject and due days), `Onboarding_Template_Item__mdt` (checklist steps), `CRM_Settings__c` (integration switch) |
| **Validation** | 7 rules (for example: no negative amounts, a Closed Lost deal needs a loss reason, an open deal cannot close in the past), each with a message that tells the user what to fix |
| **Flows** | *Lead - Initial Follow-up Task*, *Opportunity - Stage Change Follow-up* (task + custom notification to owner and manager), *Opportunity - Won Onboarding Checklist* (calls invocable Apex) |
| **Apex** | `TriggerHandler` base + one trigger per object; `LeadRoutingService`, `LeadConversionService`, `OnboardingService` (invocable, idempotent), `CompanyEnrichmentQueueable` (Named Credential callout), `SalesKpiBatch` (Batchable + Schedulable, idempotent upsert), `SalesWorkspaceController` (user mode, paginated) |
| **UI** | `salesWorkspace` LWC: Leads/Opportunities tabs, debounced search, status/stage filters, *my records* toggle, status badges, overdue flag, paging, record preview (Lightning Data Service), one-click convert, loading/empty/error states |
| **Security** | Private OWD for Lead and Opportunity, rep → manager role hierarchy, 3 least-privilege permission sets, `WITH USER_MODE` queries, secrets only in an External Credential. See the [security checklist](docs/security-checklist.md) and [permission matrix](docs/permission-matrix.md) |
| **Reporting** | 5 reports (pipeline by stage, lead conversion by source, open leads by qualification, rep activity KPIs, overdue follow-ups) and the *Sales Overview* dashboard |

Architecture diagram, automation order and the governor-limits design note: [docs/architecture.md](docs/architecture.md).

## Repository layout

```
force-app/main/default/   objects, CMDT records, Apex, trigger, flows, LWC, permission sets, queues, roles, app, tab, page
config/org-settings/      Flow setting: deploy flows as active
config/sharing/           Lead and Opportunity org-wide defaults (Private)
config/integration/       Company Enrichment External + Named Credential, principal-access permission set
analytics/                reports and dashboard
scripts/                  deploy.sh, run-apex-tests.sh, apex/sample-data.apex, apex/schedule-kpi.apex, ci/ checks
manifest/package.xml      metadata manifest for force-app
docs/                     architecture, setup, data dictionary, permission matrix, security checklist, flow test plan, traceability
```

## Quick start

```bash
npm ci
npm run verify                                   # ESLint, Prettier, Apex syntax, XML, LWC Jest (no org needed)

sf org login web --alias crm-dev                 # Developer Edition or Trailhead Playground
scripts/deploy.sh crm-dev --with-sample-data     # ordered deploy, runs all Apex tests, assigns CRM Admin
```

Prerequisites, deploy order, post-deploy setup (roles, queues, optional enrichment key) and retrieve commands: [docs/setup.md](docs/setup.md). Manual flow checks: [docs/flow-test-plan.md](docs/flow-test-plan.md).

## Design decisions

- **Custom metadata over hardcoding.** Routing, follow-up timing and onboarding steps are records an admin can change and deploy; the code finds queues by `DeveloperName`, never by Id.
- **Flow where it is simple, Apex where it must be bulk-safe.** Flows create tasks and notifications; checklist generation is invocable Apex so 200 opportunities closing together produce 200 checklists in a few queries.
- **Idempotency by external Id.** `Onboarding_Checklist__c.Opportunity_Key__c` and `Sales_Activity_KPI__c.Unique_Key__c` are unique, so re-fired automation or a re-run batch cannot create duplicates.
- **Callouts are optional and asynchronous.** Enrichment is off by default, never runs inside the trigger, and failures set a status instead of blocking lead creation.
- **`without sharing` only for system automation** (onboarding generation and KPI aggregation), with the reason written in each class.

## Known limitations

- Apex on API 67 runs database operations in user mode, so tests need the *CRM Admin* permission set on the running user. `scripts/deploy.sh` assigns it before running the tests; a production deploy (tests during deploy) would need the tests to `System.runAs` a user that has it.
- The enrichment provider is a placeholder (`example.invalid`); responses are parsed for a fixed set of fields shown in `CompanyEnrichmentQueueable`.
- Workspace paging uses `OFFSET`, which Salesforce caps at 2,000 rows; beyond that users must narrow the search.

## Troubleshooting

- `npm run verify` needs Node 22 and `npm ci` first; it does not need a Salesforce org.
- `scripts/deploy.sh` fails before deploying: log in first (`sf org login web --alias crm-dev`) with the Salesforce CLI, using a Developer Edition org or Trailhead Playground.
- Deploy order, post-deploy setup and retrieve commands: [docs/setup.md](docs/setup.md).

## Creator

Created and maintained by **Manikanth Olapuwar**: [LinkedIn](https://www.linkedin.com/in/manikanth-olapuwar-6aa813324)

Official repository: https://github.com/olapuwarmanikanth-dev/salesforce-sales-crm-automation. © 2026 Manikanth Olapuwar. See the [license](LICENSE) for permitted use and redistribution, and [NOTICE](NOTICE) and [PROVENANCE.md](PROVENANCE.md) for attribution and how to check a copy's origin.

## Licence

MIT. See [LICENSE](LICENSE).
