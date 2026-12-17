# Security review checklist

Status key: ✅ done in source and covered by a test or check · ⏳ needs an org run to confirm (see README, *Verification status*).

| # | Check | How it is met | Status |
|---|---|---|---|
| 1 | CRUD and FLS enforced for user-facing Apex | `SalesWorkspaceController` and `LeadConversionService` query `WITH USER_MODE` and use `Database.queryWithBinds(..., AccessLevel.USER_MODE)` | ⏳ `SalesWorkspaceControllerTest`, `PermissionSetAccessTest` |
| 2 | Record-level sharing | Classes serving users are `with sharing`; Lead/Opportunity OWD Private (`config/sharing`); role hierarchy rep → manager | ⏳ `recordAccessFollowsOwnershipAndTheRoleHierarchy` |
| 3 | `without sharing` used only where justified | `OnboardingService` (system automation after Closed Won, the rep may not own every related record) and `SalesKpiBatch` (counts across all reps); reasons are in each class header | ✅ code review |
| 4 | No SOQL injection | All dynamic SOQL uses bind variables through `queryWithBinds`; `LIKE` input is escaped (`escapeLike`); filter values are binds, and only fixed field names and sort orders are concatenated | ✅ `escapeLike` tests ⏳ |
| 5 | No hardcoded Ids, usernames or org Ids | Queues found by `DeveloperName`; routing in custom metadata; flows use `$Record`; the only literal is the fixed `005` User key prefix | ✅ code review, gitleaks |
| 6 | Secrets kept out of Git | Callout uses `callout:Company_Enrichment`; the API key lives in the External Credential principal, entered in Setup; endpoint in source is `example.invalid` | ✅ gitleaks in CI |
| 7 | Integration off by default | `CRM_Settings__c.Enrichment_Enabled__c` defaults to false; tests use `HttpCalloutMock` | ⏳ `CompanyEnrichmentQueueableTest` |
| 8 | Least privilege | Three permission sets layered on a minimal profile; reps cannot delete, cannot edit routing/system fields | ⏳ `PermissionSetAccessTest` |
| 9 | Errors do not leak internals | `AuraHandledException` with a user-readable message; stack traces stay in debug logs | ✅ Jest error-state tests |
| 10 | XSS in LWC | Templates bind values only (no `innerHTML`, no `lwc:dom="manual"`) | ✅ ESLint `@lwc/lwc` rules |
| 11 | Static analysis | PMD security, performance, error-prone and best-practice rules in CI | CI |
| 12 | Sample data is fictional | `scripts/apex/sample-data.apex` uses invented companies and `example.com` addresses | ✅ |

## Dependency advisories (dev tooling only)

`npm audit` reports moderate advisories in the local lint and test toolchain only: `@babel/core`, `glob` and `minimatch`, pulled in by `@salesforce/sfdx-lwc-jest`, `@lwc/eslint-plugin-lwc` and `@salesforce/eslint-config-lwc`. These packages run on a developer machine or in CI over this repository's own files and are never deployed to the org. npm's only offered fix is a semver-major downgrade of those three packages, which would break the Jest and ESLint setup, so they are tracked here instead of being forced. `npm audit --omit=dev` reports 0 vulnerabilities. Re-check when the Salesforce packages publish updates.

