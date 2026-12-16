# Flow test plan

Record-triggered flows are tested two ways:

1. **Apex tests** that perform the triggering DML and assert the flow's outcome (`LeadFollowUpFlowTest`, `OnboardingServiceTest`). They run with `RunLocalTests` during deploy.
2. **Manual checks** in the org, below, for what Apex cannot observe: the bell notification and the user experience.

Run the manual checks after `scripts/deploy.sh <alias> --with-sample-data`, logged in as a user with **CRM Admin**, and record the date, org alias and result in the last column.

## Lead - Initial Follow-up Task (`Lead_Initial_Follow_Up`)

| # | Steps | Expected | Automated by | Result |
|---|---|---|---|---|
| L1 | Create a lead with Lead Source *Other* (no routing rule matches) | Owner stays you; one open task *Initial contact: {Company}* due today + 2 on the lead | `LeadFollowUpFlowTest` | not run |
| L2 | Create a lead with Lead Source *Web*, Industry *Technology* | Owner is queue *Inbound Technology*; **no** task yet | `LeadFollowUpFlowTest` | not run |
| L3 | Change owner of the L2 lead from the queue to yourself | One task *Initial contact: …* now exists | `LeadFollowUpFlowTest` | not run |
| L4 | Edit any other field on the L3 lead | No second task | — | not run |

## Opportunity - Stage Change Follow-up (`Opportunity_Stage_Change`)

| # | Steps | Expected | Automated by | Result |
|---|---|---|---|---|
| S1 | Move *Demo - Northwind rollout* from Prospecting to Needs Analysis (fill Next Step and Next Step Due) | Task with the subject from `Stage_Follow_Up_Rule.Needs_Analysis`, due today + 3, related to the opportunity | `LeadFollowUpFlowTest` | not run |
| S2 | Same as S1 | Bell notification *Demo - Northwind rollout: Needs Analysis* for the owner, and for the owner's manager if *Manager* is set on the user | manual only | not run |
| S3 | Move to a stage with no rule (e.g. *Value Proposition*) | No task; notification still sent | manual | not run |
| S4 | Edit Amount without changing the stage | Nothing happens | manual | not run |

## Opportunity - Won Onboarding Checklist (`Opportunity_Won_Onboarding`)

| # | Steps | Expected | Automated by | Result |
|---|---|---|---|---|
| W1 | Close *Demo - Granite Peak support* as Closed Won | One `Onboarding_Checklist__c` with 5 items (from `Onboarding_Template_Item__mdt`), due dates relative to today, progress 0% | `OnboardingServiceTest` | not run |
| W2 | Edit the won opportunity again | Still exactly one checklist | `OnboardingServiceTest` (idempotency) | not run |
| W3 | Mark two items Done | Checklist shows 2/5 and 40% | manual (roll-up summary) | not run |
| W4 | Close an opportunity as Closed Lost without a Loss Reason | Blocked with *Choose a Loss Reason before closing the opportunity as lost.* | `ValidationRulesTest` | not run |
