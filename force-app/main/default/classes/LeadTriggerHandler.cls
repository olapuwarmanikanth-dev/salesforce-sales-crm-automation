/**
 * Lead automation, called from LeadTrigger.
 *  - before insert: queue routing (LeadRoutingService) and enrichment status
 *  - after insert:  optional company enrichment (CompanyEnrichmentQueueable, off by default)
 *  - after update:  copy qualification data onto the opportunity created by conversion
 */
public with sharing class LeadTriggerHandler extends TriggerHandler {
    public static final String NAME = 'LeadTriggerHandler';

    protected override String handlerName() {
        return NAME;
    }

    protected override void beforeInsert(List<SObject> newRecords) {
        List<Lead> leads = (List<Lead>) newRecords;
        LeadRoutingService.assign(leads);
        CompanyEnrichmentQueueable.markPending(leads);
    }

    protected override void afterInsert(List<SObject> newRecords) {
        CompanyEnrichmentQueueable.enqueueFor((List<Lead>) newRecords);
    }

    protected override void afterUpdate(List<SObject> newRecords, Map<Id, SObject> oldMap) {
        List<Lead> justConverted = new List<Lead>();
        for (Lead current : (List<Lead>) newRecords) {
            Lead previous = (Lead) oldMap.get(current.Id);
            if (current.IsConverted && !previous.IsConverted && current.ConvertedOpportunityId != null) {
                justConverted.add(current);
            }
        }
        LeadConversionService.copyQualificationToOpportunities(justConverted);
    }
}
