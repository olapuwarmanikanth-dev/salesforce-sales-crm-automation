# Requirements traceability

Maps each Project 6 blueprint requirement to where it is implemented and how it is checked.

Status:
- **DONE**: implemented and checked locally (Jest, ESLint, Apex syntax parse, XML, `sf project convert source`, PMD in CI).
- **DONE (org)**: deployed to a Developer Edition org on 2026-12-17 and covered by the Apex test run there (48/48 passing, 95% coverage).
- **PENDING**: needs a manual step in the org that has not been done yet.

| ID | Requirement | Implementation | Check | Status |
|---|---|---|---|---|
| A1 | Standard Account/Contact/Lead/Opportunity/Task | Lead and Opportunity fields, conversion, Task creation from flows | Apex tests | DONE (org) |
| A2 | Custom objects only with a clear use case | Product2 + `Service_Category__c` as the catalog; `Onboarding_Checklist__c`/`Onboarding_Item__c`; `Sales_Activity_KPI__c` | [architecture.md](architecture.md) | DONE |
| A3 | Fields, relationships, picklists, required, unique, help text | Master-detail items, lookups, unique external Ids, restricted picklists, help text on every custom field | [data-dictionary.md](data-dictionary.md) (generated) | DONE |
| A4 | Object model, FLS, data dictionary docs | data dictionary, permission matrix (both generated from metadata) | docs | DONE |
| B1 | Lead capture and qualification fields | `LeadSource`, `Industry`, `Need__c`, `Budget_Range__c`, `Qualification_Status__c` | `ValidationRulesTest` | DONE (org) |
| B2 | Assignment by configurable rules, no hardcoded user Ids | `Lead_Routing_Rule__mdt` → queues by DeveloperName | `LeadRoutingServiceTest` (6) | DONE (org) |
| B3 | Conversion creates or links Account/Contact/Opportunity | `LeadConversionService` (existing Account by name, Contact by email) | `LeadConversionServiceTest` (6) | DONE (org) |
| B4 | Stage, probability, close date, amount, next step | Standard fields + `Next_Step_Due__c`; workspace overdue flag | `SalesWorkspaceControllerTest` | DONE (org) |
| B5 | Flows: follow-up task, stage-change notification, onboarding | 3 record-triggered flows | `LeadFollowUpFlowTest`, `OnboardingServiceTest`, [flow-test-plan.md](flow-test-plan.md) | DONE (org) |
| B6 | Validation rules with helpful messages | 5 Opportunity + 2 Lead rules | `ValidationRulesTest` (7) asserts exact messages | DONE (org) |
| C1 | Bulk-safe services, no SOQL/DML in loops | All services; PMD `OperationWithLimitsInLoop` | 200-record tests; PMD in CI | DONE (org) |
| C2 | Trigger handler, one trigger per object | `LeadTrigger` → `LeadTriggerHandler extends TriggerHandler` | code | DONE |
| C3 | Batch Apex + Queueable | `SalesKpiBatch`, `CompanyEnrichmentQueueable` | `SalesKpiBatchTest`, `CompanyEnrichmentQueueableTest` | DONE (org) |
| C4 | Named Credential + mock callout tests | `config/integration`, `callout:Company_Enrichment`, `HttpCalloutMock` | `CompanyEnrichmentQueueableTest` (7) | DONE (org) |
| C5 | Custom metadata / settings for rules | 3 CMDTs + `CRM_Settings__c` | code | DONE |
| D1 | LWC workspace: search, filters, status, navigation | `salesWorkspace` | Jest (11 tests) | DONE (Jest, deployed); in-org use PENDING |
| D2 | LDS, loading/empty/error states | `lightning-record-view-form`; spinner, empty state, error alert with retry | Jest | DONE |
| D3 | Reports/dashboards: pipeline, conversion, rep activity, overdue | 5 reports + *Sales Overview* dashboard | deployed to org | DONE (org): all 5 run via Reports API with sample data; dashboard screenshot |
| D4 | Permission sets Rep/Manager/Admin, verified access | 3 permission sets | `PermissionSetAccessTest` (5) | DONE (org) |
| D5 | Fictional sample data | `scripts/apex/sample-data.apex` | Apex syntax check | DONE (org): loaded 2026-12-18 |
| E1 | DX structure, manifest, deploy script, org notes | `sfdx-project.json` (5 package dirs), `manifest/package.xml`, `scripts/deploy.sh`, [setup.md](setup.md) | `sf project convert source` in CI | DONE |
| E2 | Apex tests: positive, negative, bulk, permission | 48 test methods in 9 classes | org run: 48/48 pass, 95% coverage | DONE (org) |
| E3 | Prerequisites, deploy order, post-deploy setup | [setup.md](setup.md) | docs | DONE |
| S1 | CRUD/FLS + sharing; user mode | `WITH USER_MODE`, `AccessLevel.USER_MODE`, `with sharing` | [security-checklist.md](security-checklist.md) | DONE (org) |
| S2 | No hardcoded Ids/secrets | Named Credential; queues by DeveloperName | gitleaks in CI | DONE |
| S3 | Selective SOQL and pagination | LIMIT/OFFSET with clamps | `SalesWorkspaceControllerTest` | DONE (org) |
| Q1 | Flow test plan | [flow-test-plan.md](flow-test-plan.md) | manual | DONE (plan); runs pending |
| Q2 | LWC Jest | 12 tests | CI | DONE |
| DoD1 | Clean org receives metadata via documented CLI steps | `scripts/deploy.sh` | `scripts/deploy.sh` steps | DONE (org) |
| DoD2 | Lead-to-opportunity works with sample data | sample data + flow plan | lead converted → Closed Won → onboarding checklist (5 items) checked by SOQL | DONE (org) |
| DoD3 | Reports show correct sample pipeline values | analytics | Pipeline report: 3 open deals, $85,000 = sample values | DONE (org) |
| P1 | Diagram, governor-limits note, security checklist | [architecture.md](architecture.md), [security-checklist.md](security-checklist.md) | docs | DONE |
| P2 | Screenshots of the running app | [docs/screenshots](screenshots) | 6 screenshots from the org | DONE (org) |
