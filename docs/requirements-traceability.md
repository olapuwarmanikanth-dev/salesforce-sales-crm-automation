# Requirements traceability

Maps each Project 6 blueprint requirement to where it is implemented and how it is checked.

Status:
- **DONE**: implemented and checked locally (Jest, ESLint, Apex syntax parse, XML, `sf project convert source`, PMD in CI).
- **BUILT, ORG-UNVERIFIED**: written, but Apex compilation, Apex tests, flow activation and report rendering can only be proven by deploying to an org. That has not happened yet (see README).
- **BLOCKED**: cannot be completed without an action from the owner.

| ID | Requirement | Implementation | Check | Status |
|---|---|---|---|---|
| A1 | Standard Account/Contact/Lead/Opportunity/Task | Lead and Opportunity fields, conversion, Task creation from flows | Apex tests | BUILT, ORG-UNVERIFIED |
| A2 | Custom objects only with a clear use case | Product2 + `Service_Category__c` as the catalog; `Onboarding_Checklist__c`/`Onboarding_Item__c`; `Sales_Activity_KPI__c` | [architecture.md](architecture.md) | DONE |
| A3 | Fields, relationships, picklists, required, unique, help text | Master-detail items, lookups, unique external Ids, restricted picklists, help text on every custom field | [data-dictionary.md](data-dictionary.md) (generated) | DONE |
| A4 | Object model, FLS, data dictionary docs | data dictionary, permission matrix (both generated from metadata) | docs | DONE |
| B1 | Lead capture and qualification fields | `LeadSource`, `Industry`, `Need__c`, `Budget_Range__c`, `Qualification_Status__c` | `ValidationRulesTest` | BUILT, ORG-UNVERIFIED |
| B2 | Assignment by configurable rules, no hardcoded user Ids | `Lead_Routing_Rule__mdt` → queues by DeveloperName | `LeadRoutingServiceTest` (6) | BUILT, ORG-UNVERIFIED |
| B3 | Conversion creates or links Account/Contact/Opportunity | `LeadConversionService` (existing Account by name, Contact by email) | `LeadConversionServiceTest` (6) | BUILT, ORG-UNVERIFIED |
| B4 | Stage, probability, close date, amount, next step | Standard fields + `Next_Step_Due__c`; workspace overdue flag | `SalesWorkspaceControllerTest` | BUILT, ORG-UNVERIFIED |
| B5 | Flows: follow-up task, stage-change notification, onboarding | 3 record-triggered flows | `LeadFollowUpFlowTest`, `OnboardingServiceTest`, [flow-test-plan.md](flow-test-plan.md) | BUILT, ORG-UNVERIFIED |
| B6 | Validation rules with helpful messages | 5 Opportunity + 2 Lead rules | `ValidationRulesTest` (7) asserts exact messages | BUILT, ORG-UNVERIFIED |
| C1 | Bulk-safe services, no SOQL/DML in loops | All services; PMD `OperationWithLimitsInLoop` | 200-record tests; PMD in CI | BUILT, ORG-UNVERIFIED |
| C2 | Trigger handler, one trigger per object | `LeadTrigger` → `LeadTriggerHandler extends TriggerHandler` | code | DONE |
| C3 | Batch Apex + Queueable | `SalesKpiBatch`, `CompanyEnrichmentQueueable` | `SalesKpiBatchTest`, `CompanyEnrichmentQueueableTest` | BUILT, ORG-UNVERIFIED |
| C4 | Named Credential + mock callout tests | `config/integration`, `callout:Company_Enrichment`, `HttpCalloutMock` | `CompanyEnrichmentQueueableTest` (7) | BUILT, ORG-UNVERIFIED |
| C5 | Custom metadata / settings for rules | 3 CMDTs + `CRM_Settings__c` | code | DONE |
| D1 | LWC workspace: search, filters, status, navigation | `salesWorkspace` | Jest (11 tests) | DONE (Jest); in-org rendering ORG-UNVERIFIED |
| D2 | LDS, loading/empty/error states | `lightning-record-view-form`; spinner, empty state, error alert with retry | Jest | DONE |
| D3 | Reports/dashboards: pipeline, conversion, rep activity, overdue | 5 reports + *Sales Overview* dashboard | `sf project convert source` | BUILT, ORG-UNVERIFIED |
| D4 | Permission sets Rep/Manager/Admin, verified access | 3 permission sets | `PermissionSetAccessTest` (5) | BUILT, ORG-UNVERIFIED |
| D5 | Fictional sample data | `scripts/apex/sample-data.apex` | Apex syntax check | DONE (script); load ORG-UNVERIFIED |
| E1 | DX structure, manifest, deploy script, org notes | `sfdx-project.json` (5 package dirs), `manifest/package.xml`, `scripts/deploy.sh`, [setup.md](setup.md) | `sf project convert source` in CI | DONE |
| E2 | Apex tests: positive, negative, bulk, permission | 47 test methods in 9 classes | org run | BUILT, ORG-UNVERIFIED |
| E3 | Prerequisites, deploy order, post-deploy setup | [setup.md](setup.md) | docs | DONE |
| S1 | CRUD/FLS + sharing; user mode | `WITH USER_MODE`, `AccessLevel.USER_MODE`, `with sharing` | [security-checklist.md](security-checklist.md) | BUILT, ORG-UNVERIFIED |
| S2 | No hardcoded Ids/secrets | Named Credential; queues by DeveloperName | gitleaks in CI | DONE |
| S3 | Selective SOQL and pagination | LIMIT/OFFSET with clamps | `SalesWorkspaceControllerTest` | BUILT, ORG-UNVERIFIED |
| Q1 | Flow test plan | [flow-test-plan.md](flow-test-plan.md) | manual | DONE (plan); runs pending |
| Q2 | LWC Jest | 12 tests | CI | DONE |
| DoD1 | Clean org receives metadata via documented CLI steps | `scripts/deploy.sh` | needs org | **BLOCKED** (org login expired; owner must re-authenticate) |
| DoD2 | Lead-to-opportunity works with sample data | sample data + flow plan | needs org | **BLOCKED** |
| DoD3 | Reports show correct sample pipeline values | analytics | needs org | **BLOCKED** |
| P1 | Diagram, governor-limits note, security checklist | [architecture.md](architecture.md), [security-checklist.md](security-checklist.md) | docs | DONE |
| P2 | Screenshots of the running app | — | needs org | **BLOCKED** |
