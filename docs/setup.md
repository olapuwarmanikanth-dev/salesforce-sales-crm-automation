# Org setup, deployment and test execution

## Prerequisites

- A **Developer Edition** org, Trailhead Playground or scratch org. No paid features or licences are used.
- [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) (`sf`) v2. Built against API **67.0**.
- Node.js 22+ for the local checks (LWC Jest, ESLint, Apex syntax).
- Org features used: Flow, Custom Notifications, Named/External Credentials, Reports and Dashboards, Lead conversion. All are on by default in Developer Edition.
- The deploying user needs *Modify All Data* and *Customize Application* (System Administrator).

## 1. Authorise an org

```bash
sf org login web --alias crm-dev --set-default        # Developer Edition / Playground
# or a scratch org (needs a Dev Hub):
sf org create scratch --definition-file config/project-scratch-def.json --alias crm-scratch --duration-days 7 --set-default
```

## 2. Deploy (order matters)

`scripts/deploy.sh <alias> [--with-sample-data]` runs these steps:

| Step | Source | Why this order |
|---|---|---|
| 1 | `config/org-settings`, `config/sharing` | Turns on "deploy flows as active" and sets Lead/Opportunity OWD to Private before code that relies on them |
| 2 | `force-app` with `--test-level NoTestRun` | Objects, CMDT, Apex, flows, LWC, permission sets, queues, roles. Tests run in step 6, after the permission sets are assigned (Apex runs in user mode, so tests need the field access those sets grant) |
| 3 | `config/integration` | External Credential, Named Credential and principal-access permission set. Separate because some orgs need the credential configured by an admin |
| 4 | `analytics` | Reports and dashboard reference fields from step 2 |
| 5 | `sf org assign permset` | Gives the running user *CRM Admin* and *Company Enrichment Access* |
| 6 | `sf apex run test --test-level RunLocalTests --code-coverage` | All 9 Apex test classes (48 methods); last run 48/48 passing, 95% org-wide coverage |

Manual equivalent of step 2:

```bash
sf project deploy start --source-dir force-app --test-level NoTestRun --target-org crm-dev --wait 40
sf org assign permset --target-org crm-dev --name CRM_Admin --name Company_Enrichment_Access
sf apex run test --target-org crm-dev --test-level RunLocalTests --code-coverage --wait 30
```

A metadata-format manifest of `force-app` is kept in `manifest/package.xml` for change sets or `--manifest` deploys.

## 3. Post-deployment setup (manual, in Setup)

1. **Users and roles.** Set each user's *Role* (`Sales Manager` or `Sales Rep`) and *Manager* field. Assign one of the permission sets *Sales Rep*, *Sales Manager* or *CRM Admin*.
2. **Queues.** Add reps to the *Inbound Technology* and *Inbound General* queues so they can take routed leads.
3. **Lead conversion status.** The converted status is the org's `LeadStatus` with *Converted* checked (the default *Closed - Converted* works).
4. **Optional enrichment callout** (off by default):
   - Setup → Named Credentials → External Credentials → *Company Enrichment* → principal *Default* → add authentication parameter `ApiKey` with your provider's key. The key is stored by Salesforce; it is never in Git.
   - Edit the *Company Enrichment* Named Credential URL to your provider's base URL (source ships `https://enrichment.example.invalid`).
   - Setup → Custom Settings → *CRM Settings* → Manage → set *Enrichment Enabled*.
5. **Nightly KPIs** (optional): `sf apex run --file scripts/apex/schedule-kpi.apex --target-org crm-dev`.
6. **App.** App Launcher → *Sales CRM*. The *Sales Workspace* tab hosts the LWC.

## 4. Run tests

```bash
npm ci && npm run verify                    # local: ESLint, Prettier, Apex syntax, XML, LWC Jest
scripts/run-apex-tests.sh crm-dev          # org: all local Apex tests with coverage
```

## 5. Retrieve changes made in the org

```bash
sf project retrieve start --source-dir force-app --target-org crm-dev
sf project retrieve start --metadata Report:Sales_CRM_Reports/Pipeline_By_Stage --target-org crm-dev
```

## Clean-up

Scratch orgs expire on their own. In a Developer Edition org, delete the sample records (`Name LIKE 'Demo - %'`) and the *Sales KPI nightly* scheduled job.
