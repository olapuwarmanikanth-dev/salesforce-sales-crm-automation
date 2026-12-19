# Architecture

## Lead → Account/Contact → Opportunity → Onboarding

```mermaid
flowchart LR
    subgraph Capture
        W[Web / trade show / phone lead] --> L[Lead<br/>Qualification_Status__c = New]
    end
    L -- "before insert: LeadRoutingService<br/>(Lead_Routing_Rule__mdt)" --> Q[Queue<br/>Inbound_Technology / Inbound_General]
    L -- "after insert: CompanyEnrichmentQueueable<br/>(optional, Named Credential)" --> X[(Enrichment API)]
    Q -- "rep takes ownership" --> F1[Flow: Lead - Initial Follow-up Task<br/>Task due in 2 days]
    L -- "Qualified" --> C{LeadConversionService<br/>from Sales Workspace LWC}
    C -- "match by name or create" --> A[Account]
    C -- "match by email or create" --> CT[Contact]
    C --> O[Opportunity<br/>Budget/Need copied from Lead]
    O -- "stage changes" --> F2[Flow: Stage Change Follow-up<br/>Task from Stage_Follow_Up_Rule__mdt<br/>+ notification to owner and manager]
    O -- "Closed Won" --> F3[Flow: Won Onboarding Checklist]
    F3 -- "invocable OnboardingService" --> OC[Onboarding_Checklist__c]
    OC --> OI[Onboarding_Item__c x N<br/>from Onboarding_Template_Item__mdt]
    O -. "nightly SalesKpiBatch" .-> K[Sales_Activity_KPI__c<br/>per rep per month]
```

## Components

| Layer | What | Why this tool |
|---|---|---|
| Data model | Standard Lead, Account, Contact, Opportunity, Task, Product2 (`Service_Category__c` makes it the service catalog); custom `Onboarding_Checklist__c` → `Onboarding_Item__c` (master-detail), `Sales_Activity_KPI__c` | Standard objects keep conversion, forecasting and reports working; custom objects only where nothing standard fits |
| Configuration | `Lead_Routing_Rule__mdt`, `Stage_Follow_Up_Rule__mdt`, `Onboarding_Template_Item__mdt`, `CRM_Settings__c` (hierarchy) | Admins change routing, follow-up timing and onboarding steps without code; metadata deploys with the app |
| Declarative | 7 validation rules, 3 record-triggered flows, queues, roles, permission sets | Simple record-level rules belong in point-and-click tools |
| Apex | One trigger (`LeadTrigger`) → `LeadTriggerHandler` → services; invocable `OnboardingService`; `CompanyEnrichmentQueueable`; `SalesKpiBatch` (Batchable + Schedulable); `SalesWorkspaceController` | Routing needs ordered rule matching, conversion needs dedupe and bulk handling, KPIs need aggregates over many records: easier to test and bulkify in Apex |
| UI | `salesWorkspace` LWC on the *Sales Workspace* app page, `lightning-record-view-form` for the detail panel | Search, filters, paging and convert in one screen; Lightning Data Service handles record display and FLS |
| Reporting | 5 reports and the *Sales Overview* dashboard (`analytics/`) | Pipeline by stage, lead conversion, rep activity, overdue follow-ups, open leads by qualification |

## Trigger and automation order on Lead insert

1. `LeadTrigger` before insert → `LeadRoutingService` assigns a queue from the first matching active rule (lowest `Sort_Order__c`) and records the rule in `Routing_Rule__c`; enrichment status is set to *Pending* when enrichment is on.
2. After insert → `CompanyEnrichmentQueueable` is enqueued in chunks of 50 leads (only if `CRM_Settings__c.Enrichment_Enabled__c`).
3. After-save flow *Lead - Initial Follow-up Task* creates a task only when a **user** owns the lead (queues cannot own tasks). A queued lead gets its task when a rep takes ownership.

`TriggerHandler.bypass('LeadTriggerHandler')` lets data loads skip the handler; it is used in tests only.

## Apex governor-limits design note

- **No SOQL or DML inside loops.** Every service collects Ids first, queries once, builds maps, and does one DML per object type. Tests insert 200 leads / opportunities at once (`LeadRoutingServiceTest`, `OnboardingServiceTest`) to prove it.
- **Custom metadata** is read with `getAll()`, which does not count against the SOQL limit.
- **Conversion** is capped at 100 leads per call (`LeadConversionService.MAX_PER_CALL`); `Database.convertLead` has its own per-transaction limits, and the UI converts one lead at a time.
- **Callouts** never run in a trigger: the trigger enqueues a Queueable (`Database.AllowsCallouts`), each job handles at most 50 leads, staying well under the 100-callouts-per-transaction limit, and a failed callout marks the lead *Failed* instead of throwing. A `Finalizer` marks leads still *Pending* as *Failed* if the job itself crashes (for example on a limit).
- **KPIs** use `Database.Batchable` with a `QueryLocator` over active users and aggregate (`GROUP BY OwnerId`) queries per scope chunk, so record volume does not hit the 50,000-row query limit per transaction. Results are upserted on `Unique_Key__c` (rep + month), so re-running the batch is idempotent.
- **Workspace queries** are paginated (`LIMIT`/`OFFSET`, page size clamped to 1–50, offset capped at 2,000, the platform's OFFSET maximum), filter on indexed fields where possible, and escape `LIKE` input.
- **Onboarding** generation is idempotent: `Opportunity_Key__c` is a unique external Id on the checklist, so a re-fired flow cannot create a second checklist for the same opportunity.

## Sharing and security model

See [permission-matrix.md](permission-matrix.md) and [security-checklist.md](security-checklist.md).

## Data model (ERD)

Custom objects and the standard objects they connect to. Custom metadata types (`Lead_Routing_Rule__mdt`, `Stage_Follow_Up_Rule__mdt`, `Onboarding_Template_Item__mdt`) and the `CRM_Settings__c` hierarchy setting are configuration, not related records, so they are listed in [data-dictionary.md](data-dictionary.md) instead.

```mermaid
erDiagram
    Lead ||--o| Opportunity : "converts to (copies qualification fields)"
    Account ||--o{ Opportunity : has
    Opportunity ||--o| Onboarding_Checklist__c : "Closed Won creates"
    Account ||--o{ Onboarding_Checklist__c : "Account__c"
    Onboarding_Checklist__c ||--|{ Onboarding_Item__c : "Checklist__c (master-detail)"
    User ||--o{ Sales_Activity_KPI__c : "Sales_Rep__c"

    Lead {
        picklist Qualification_Status__c
        picklist Budget_Range__c
        longtext Need__c
        picklist Disqualification_Reason__c
        text Routing_Rule__c
        picklist Enrichment_Status__c
    }
    Opportunity {
        picklist Budget_Range__c
        longtext Customer_Need__c
        picklist Loss_Reason__c
        date Next_Step_Due__c
    }
    Onboarding_Checklist__c {
        lookup Opportunity__c FK
        lookup Account__c FK
        text Opportunity_Key__c UK
        picklist Status__c
        date Due_Date__c
        rollup Items_Total__c
        rollup Items_Done__c
        percent_formula Progress__c
    }
    Onboarding_Item__c {
        masterdetail Checklist__c FK
        number Sequence__c
        checkbox Done__c
        date Due_Date__c
    }
    Sales_Activity_KPI__c {
        lookup Sales_Rep__c FK
        date Period_Start__c
        text Unique_Key__c UK
        number Leads_Converted__c
        number Opportunities_Won__c
        currency Won_Amount__c
    }
```

---

Created and maintained by Manikanth Olapuwar. Official repository: https://github.com/olapuwarmanikanth-dev/salesforce-sales-crm-automation. See [NOTICE](../NOTICE).
