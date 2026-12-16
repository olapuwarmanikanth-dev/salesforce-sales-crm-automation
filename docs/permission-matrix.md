# Permission matrix

Generated from `force-app/main/default/permissionsets`. Users get a minimal profile (for example *Minimum Access - Salesforce*) plus one of these permission sets. `Company_Enrichment_Access` (in `config/integration`) only grants use of the named principal.

Object letters: C create, R read, E edit, D delete, V view all, M modify all.

## Record access

- Lead and Opportunity organisation-wide defaults are **Private** (`config/sharing`). Reps see records they own; the role hierarchy (`Sales_Rep` reports to `Sales_Manager`) lets managers see their team's records.
- `Onboarding_Checklist__c` is Private; `Onboarding_Item__c` is Controlled by Parent.
- Leads routed to a queue are visible to queue members until a rep takes ownership.
- Apex that serves the UI runs `with sharing` and queries/DML in `USER_MODE`, so CRUD, FLS and sharing apply. `OnboardingService` and `SalesKpiBatch` run `without sharing` on purpose (system automation); the reasons are written in each class header.

## Objects

| Object | Sales Rep | Sales Manager | CRM Admin |
|---|---|---|---|
| `Account` | CRE | CRE | CRED |
| `Contact` | CRE | CRE | CRED |
| `Lead` | CRE | CRED | CREDVM |
| `Onboarding_Checklist__c` | RE | CRED | CREDVM |
| `Onboarding_Item__c` | RE | CRED | CREDVM |
| `Opportunity` | CRE | CRED | CREDVM |
| `Product2` | R | R | CRED |
| `Sales_Activity_KPI__c` | R | R | CREDVM |

## Fields

| Field | Sales Rep | Sales Manager | CRM Admin |
|---|---|---|---|
| `Lead.Budget_Range__c` | Edit | Edit | Edit |
| `Lead.Disqualification_Reason__c` | Edit | Edit | Edit |
| `Lead.Enrichment_Status__c` | Read | Read | Edit |
| `Lead.Need__c` | Edit | Edit | Edit |
| `Lead.Qualification_Status__c` | Edit | Edit | Edit |
| `Lead.Routing_Rule__c` | Read | Read | Edit |
| `Onboarding_Checklist__c.Account__c` | Read | Read | Edit |
| `Onboarding_Checklist__c.Due_Date__c` | Edit | Edit | Edit |
| `Onboarding_Checklist__c.Items_Done__c` | Read | Read | Read |
| `Onboarding_Checklist__c.Items_Total__c` | Read | Read | Read |
| `Onboarding_Checklist__c.Opportunity_Key__c` | Read | Read | Read |
| `Onboarding_Checklist__c.Opportunity__c` | Read | Read | Edit |
| `Onboarding_Checklist__c.Progress__c` | Read | Read | Read |
| `Onboarding_Checklist__c.Status__c` | Edit | Edit | Edit |
| `Onboarding_Item__c.Done__c` | Edit | Edit | Edit |
| `Onboarding_Item__c.Due_Date__c` | Edit | Edit | Edit |
| `Onboarding_Item__c.Sequence__c` | Read | Read | Edit |
| `Opportunity.Budget_Range__c` | Edit | Edit | Edit |
| `Opportunity.Customer_Need__c` | Edit | Edit | Edit |
| `Opportunity.Loss_Reason__c` | Edit | Edit | Edit |
| `Opportunity.Next_Step_Due__c` | Edit | Edit | Edit |
| `Product2.Service_Category__c` | Read | Read | Edit |
| `Sales_Activity_KPI__c.Leads_Converted__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Opportunities_Created__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Opportunities_Won__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Overdue_Follow_Ups__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Period_Start__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Sales_Rep__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Tasks_Completed__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Unique_Key__c` | Read | Read | Read |
| `Sales_Activity_KPI__c.Won_Amount__c` | Read | Read | Read |

## Apex classes

| Class | Sales Rep | Sales Manager | CRM Admin |
|---|---|---|---|
| `SalesKpiBatch` | – | – | ✓ |
| `SalesWorkspaceController` | ✓ | ✓ | ✓ |

## Verified by tests

`PermissionSetAccessTest` creates a user per permission set and checks: reps can create and edit but not delete, and cannot edit system fields such as `Routing_Rule__c`; managers can delete but cannot create KPI rows; admins can maintain configuration fields; a user with no permission set gets no CRM access; record access follows ownership and the role hierarchy. These tests have **not yet been run in an org** (see README, *Verification status*).
