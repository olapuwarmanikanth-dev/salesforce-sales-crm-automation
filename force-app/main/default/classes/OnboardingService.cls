/**
 * Creates one onboarding checklist (with items copied from Onboarding_Template_Item__mdt) for
 * each Closed Won opportunity. Called by the Opportunity_Won_Onboarding flow.
 *
 * Runs without sharing on purpose: it is automation triggered by a won deal, it must see every
 * existing checklist to stay idempotent, and it creates records owned by the opportunity owner.
 * Its only input is opportunity Ids, and it can only ever create checklists for won deals.
 * Idempotent: the unique Opportunity_Key__c field stops a second checklist for the same deal.
 */
public without sharing class OnboardingService {
    @TestVisible
    private static List<Onboarding_Template_Item__mdt> templateOverride;

    public class Request {
        @InvocableVariable(label='Opportunity Id' required=true)
        public Id opportunityId;
    }

    @InvocableMethod(
        label='Generate Onboarding Checklist'
        description='Creates one checklist per Closed Won opportunity from the onboarding template. Safe to call more than once.'
        category='Sales CRM'
    )
    public static void generateFromFlow(List<Request> requests) {
        Set<Id> ids = new Set<Id>();
        for (Request request : requests) {
            if (request != null && request.opportunityId != null) {
                ids.add(request.opportunityId);
            }
        }
        generate(ids);
    }

    /** Returns the number of checklists created. */
    public static Integer generate(Set<Id> opportunityIds) {
        if (opportunityIds == null || opportunityIds.isEmpty()) {
            return 0;
        }
        Set<Id> alreadyDone = new Set<Id>();
        for (Onboarding_Checklist__c existing : [
            SELECT Opportunity__c
            FROM Onboarding_Checklist__c
            WHERE Opportunity__c IN :opportunityIds
            WITH SYSTEM_MODE
        ]) {
            alreadyDone.add(existing.Opportunity__c);
        }

        List<Onboarding_Template_Item__mdt> template = templateItems();
        Integer longestOffset = 0;
        for (Onboarding_Template_Item__mdt item : template) {
            longestOffset = Math.max(longestOffset, offsetDays(item));
        }

        List<Onboarding_Checklist__c> checklists = new List<Onboarding_Checklist__c>();
        Map<String, Opportunity> opportunityByKey = new Map<String, Opportunity>();
        for (Opportunity opportunity : [
            SELECT Id, AccountId, OwnerId, CloseDate
            FROM Opportunity
            WHERE Id IN :opportunityIds AND IsWon = TRUE
            WITH SYSTEM_MODE
        ]) {
            if (alreadyDone.contains(opportunity.Id)) {
                continue;
            }
            String key = String.valueOf(opportunity.Id);
            opportunityByKey.put(key, opportunity);
            checklists.add(
                new Onboarding_Checklist__c(
                    Opportunity__c = opportunity.Id,
                    Account__c = opportunity.AccountId,
                    OwnerId = opportunity.OwnerId,
                    Status__c = 'Not Started',
                    Opportunity_Key__c = key,
                    Due_Date__c = opportunity.CloseDate.addDays(longestOffset)
                )
            );
        }
        if (checklists.isEmpty()) {
            return 0;
        }

        // allOrNone = false: if a concurrent run already created a checklist for the same deal,
        // the unique key rejects only that row instead of failing the whole transaction.
        List<Database.SaveResult> saved = Database.insert(checklists, false, AccessLevel.SYSTEM_MODE);
        List<Onboarding_Item__c> items = new List<Onboarding_Item__c>();
        Integer created = 0;
        for (Integer i = 0; i < saved.size(); i++) {
            if (!saved[i].isSuccess()) {
                continue;
            }
            created++;
            Onboarding_Checklist__c checklist = checklists[i];
            Date closeDate = opportunityByKey.get(checklist.Opportunity_Key__c).CloseDate;
            for (Onboarding_Template_Item__mdt item : template) {
                items.add(
                    new Onboarding_Item__c(
                        Checklist__c = checklist.Id,
                        Name = item.MasterLabel.left(80),
                        Sequence__c = item.Sequence__c,
                        Due_Date__c = closeDate.addDays(offsetDays(item))
                    )
                );
            }
        }
        if (!items.isEmpty()) {
            Database.insert(items, true, AccessLevel.SYSTEM_MODE);
        }
        return created;
    }

    private static Integer offsetDays(Onboarding_Template_Item__mdt item) {
        return item.Due_Offset_Days__c == null ? 0 : item.Due_Offset_Days__c.intValue();
    }

    private static List<Onboarding_Template_Item__mdt> templateItems() {
        if (templateOverride != null) {
            return templateOverride;
        }
        return [
            SELECT MasterLabel, Sequence__c, Due_Offset_Days__c
            FROM Onboarding_Template_Item__mdt
            WHERE Active__c = TRUE
            ORDER BY Sequence__c ASC
        ];
    }
}
