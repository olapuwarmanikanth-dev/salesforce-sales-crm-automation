# Data dictionary

Generated from `force-app/main/default/objects` metadata. Standard objects list only the custom fields this project adds.

## CRM_Settings__c

Org/profile/user switches for optional integrations. Defaults keep every external callout off.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Enrichment_Enabled__c` (Enrichment Enabled) | Checkbox |  | Turn on the company enrichment callout for new leads (needs the Company_Enrichment named credential configured). |

## Lead

| Field | Type | Details | Help text |
|---|---|---|---|
| `Budget_Range__c` (Budget Range) | Picklist | values: Under 10k, 10k-50k, 50k-250k, Over 250k, Unknown | Approximate budget the prospect stated for this need. |
| `Disqualification_Reason__c` (Disqualification Reason) | Picklist | values: No budget, No need, No authority, Bad timing, Duplicate, Competitor | Required when Qualification Status is Disqualified. |
| `Enrichment_Status__c` (Enrichment Status) | Picklist | values: Not Requested, Pending, Enriched, Failed | Result of the optional company enrichment callout. |
| `Need__c` (Customer Need) | LongTextArea | length 5000 | What problem the prospect wants solved, in their words. |
| `Qualification_Status__c` (Qualification Status) | Picklist | values: New, Working, Qualified, Disqualified | Sales qualification outcome. Only Qualified leads can be converted from the Sales Workspace. |
| `Routing_Rule__c` (Routing Rule) | Text | length 80 | Developer name of the Lead Routing Rule that assigned this lead (blank if not auto-routed). |

## Lead_Routing_Rule__mdt

Maps lead source (and optionally industry) to a queue. Lowest Sort Order wins.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Active__c` (Active) | Checkbox |  | Inactive rules are ignored. |
| `Industry__c` (Industry) | Text | length 80 | Industry value; blank matches any industry. |
| `Lead_Source__c` (Lead Source) | Text | length 80 | Lead Source value this rule applies to (required). |
| `Queue_Developer_Name__c` (Queue Developer Name) | Text | length 80 | Developer name of the target lead queue (never a record Id). |
| `Sort_Order__c` (Sort Order) | Number |  | Rules are evaluated in ascending order; first match wins. |

## Onboarding_Checklist__c

One per Closed Won opportunity: the steps to onboard the new customer. Generated from Onboarding Template Item metadata. Sharing: Private.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Account__c` (Account) | Lookup | → Account | Customer account being onboarded. |
| `Due_Date__c` (Due Date) | Date |  | Date by which every item should be done (latest item due date). |
| `Items_Done__c` (Items Done) | Summary | count of Onboarding_Item__c.Checklist__c | Number of completed checklist items. |
| `Items_Total__c` (Items Total) | Summary | count of Onboarding_Item__c.Checklist__c | Number of checklist items. |
| `Opportunity_Key__c` (Opportunity Key) | Text | unique; external Id; length 18 | Opportunity Id, unique: guarantees at most one checklist per opportunity even if generation runs twice. |
| `Opportunity__c` (Opportunity) | Lookup | → Opportunity | The Closed Won opportunity this checklist onboards. |
| `Progress__c` (Progress) | Percent | formula: `IF(Items_Total__c = 0, 0, Items_Done__c / Items_Total__c)` | Share of items done. |
| `Status__c` (Status) | Picklist | values: Not Started, In Progress, Complete | Overall onboarding status. |

## Onboarding_Item__c

One step of an onboarding checklist. Sharing: ControlledByParent.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Checklist__c` (Checklist) | MasterDetail | → Onboarding_Checklist__c | Parent checklist. |
| `Done__c` (Done) | Checkbox |  | Tick when this step is complete. |
| `Due_Date__c` (Due Date) | Date |  | When this step is due. |
| `Sequence__c` (Sequence) | Number |  | Order of the step in the checklist. |

## Onboarding_Template_Item__mdt

Steps copied into every new onboarding checklist.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Active__c` (Active) | Checkbox |  | Inactive items are not copied. |
| `Due_Offset_Days__c` (Due Offset Days) | Number |  | Item due date = close date + this many days. |
| `Sequence__c` (Sequence) | Number |  | Order of the step. |

## Opportunity

| Field | Type | Details | Help text |
|---|---|---|---|
| `Budget_Range__c` (Budget Range) | Picklist | values: Under 10k, 10k-50k, 50k-250k, Over 250k, Unknown | Copied from the converted lead. |
| `Customer_Need__c` (Customer Need) | LongTextArea | length 5000 | Copied from the converted lead. |
| `Loss_Reason__c` (Loss Reason) | Picklist | values: Price, Product fit, Competitor, No decision, Timing, Other | Required when the stage is Closed Lost. |
| `Next_Step_Due__c` (Next Step Due) | Date |  | When the Next Step should happen. Required after Qualification. |

## Product2

| Field | Type | Details | Help text |
|---|---|---|---|
| `Service_Category__c` (Service Category) | Picklist | values: Implementation, Subscription, Training, Support | Groups the catalogue into the service lines sold. |

## Sales_Activity_KPI__c

Monthly activity snapshot per sales rep, rebuilt by SalesKpiBatch (idempotent upsert on Unique Key). Owned by the rep, so the role hierarchy gives managers their team's rows. Sharing: Private.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Leads_Converted__c` (Leads Converted) | Number |  | Leads owned by the rep and converted during the month. |
| `Opportunities_Created__c` (Opportunities Created) | Number |  | Opportunities the rep created during the month. |
| `Opportunities_Won__c` (Opportunities Won) | Number |  | Opportunities the rep closed as won during the month. |
| `Overdue_Follow_Ups__c` (Overdue Follow-ups) | Number |  | Open tasks past their due date when the snapshot was taken. |
| `Period_Start__c` (Period Start) | Date |  | First day of the month this snapshot covers. |
| `Sales_Rep__c` (Sales Rep) | Lookup | → User | The rep these numbers describe. |
| `Tasks_Completed__c` (Tasks Completed) | Number |  | Tasks the rep closed during the month. |
| `Unique_Key__c` (Unique Key) | Text | unique; external Id; length 40 | Rep Id + period (YYYY-MM). Upsert key that makes the batch idempotent. |
| `Won_Amount__c` (Won Amount) | Currency |  | Total amount of opportunities won during the month. |

## Stage_Follow_Up_Rule__mdt

Follow-up task created when an opportunity enters a stage.

| Field | Type | Details | Help text |
|---|---|---|---|
| `Active__c` (Active) | Checkbox |  | Inactive rules are ignored. |
| `Follow_Up_Days__c` (Follow-up Days) | Number |  | Task due date = today + this many days. |
| `Stage__c` (Stage) | Text | length 80 | Opportunity stage (API value). |
| `Task_Subject__c` (Task Subject) | Text | length 120 | Subject of the follow-up task. |

## Custom metadata records

- `Lead_Routing_Rule.Trade_Show_Any` (Trade Show - any industry): Active__c=true, Industry__c=, Lead_Source__c=Trade Show, Queue_Developer_Name__c=Inbound_General, Sort_Order__c=30
- `Lead_Routing_Rule.Web_Any_Industry` (Web - any industry): Active__c=true, Industry__c=, Lead_Source__c=Web, Queue_Developer_Name__c=Inbound_General, Sort_Order__c=20
- `Lead_Routing_Rule.Web_Technology` (Web - Technology): Active__c=true, Industry__c=Technology, Lead_Source__c=Web, Queue_Developer_Name__c=Inbound_Technology, Sort_Order__c=10
- `Onboarding_Template_Item.Data_Migration` (Agree data migration plan): Active__c=true, Due_Offset_Days__c=10, Sequence__c=3
- `Onboarding_Template_Item.Go_Live_Review` (Go-live review): Active__c=true, Due_Offset_Days__c=30, Sequence__c=5
- `Onboarding_Template_Item.Kickoff_Call` (Kickoff call with the customer): Active__c=true, Due_Offset_Days__c=3, Sequence__c=1
- `Onboarding_Template_Item.Provision_Access` (Provision user access): Active__c=true, Due_Offset_Days__c=5, Sequence__c=2
- `Onboarding_Template_Item.Training` (Run admin training): Active__c=true, Due_Offset_Days__c=15, Sequence__c=4
- `Stage_Follow_Up_Rule.Needs_Analysis` (Needs Analysis): Active__c=true, Follow_Up_Days__c=3, Stage__c=Needs Analysis, Task_Subject__c=Confirm requirements and decision process
- `Stage_Follow_Up_Rule.Negotiation` (Negotiation/Review): Active__c=true, Follow_Up_Days__c=2, Stage__c=Negotiation/Review, Task_Subject__c=Agree final terms
- `Stage_Follow_Up_Rule.Proposal` (Proposal/Price Quote): Active__c=true, Follow_Up_Days__c=5, Stage__c=Proposal/Price Quote, Task_Subject__c=Follow up on the proposal
