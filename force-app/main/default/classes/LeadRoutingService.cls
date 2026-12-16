/**
 * Assigns new leads to queues using Lead_Routing_Rule__mdt records. Rules name queues by
 * developer name, never by record Id, so the same metadata works in every org.
 * Bulk-safe: one query for the rules and one for the queues, whatever the number of leads.
 * Leads whose source has no rule keep the owner they were created with.
 */
public with sharing class LeadRoutingService {
    @TestVisible
    private static List<Lead_Routing_Rule__mdt> rulesOverride;

    public static void assign(List<Lead> leads) {
        if (leads == null || leads.isEmpty()) {
            return;
        }
        List<Lead_Routing_Rule__mdt> rules = activeRules();
        if (rules.isEmpty()) {
            return;
        }
        Map<String, Id> queueIds = queueIdsByName(rules);
        for (Lead lead : leads) {
            if (String.isNotBlank(lead.Routing_Rule__c)) {
                continue; // already routed explicitly (for example by a data load)
            }
            for (Lead_Routing_Rule__mdt rule : rules) {
                Id queueId = queueIds.get(rule.Queue_Developer_Name__c);
                if (queueId != null && matches(rule, lead)) {
                    lead.OwnerId = queueId;
                    lead.Routing_Rule__c = rule.DeveloperName;
                    break;
                }
            }
        }
    }

    @TestVisible
    private static Boolean matches(Lead_Routing_Rule__mdt rule, Lead lead) {
        if (String.isBlank(rule.Lead_Source__c) || rule.Lead_Source__c != lead.LeadSource) {
            return false;
        }
        return String.isBlank(rule.Industry__c) || rule.Industry__c == lead.Industry;
    }

    private static Map<String, Id> queueIdsByName(List<Lead_Routing_Rule__mdt> rules) {
        Set<String> names = new Set<String>();
        for (Lead_Routing_Rule__mdt rule : rules) {
            names.add(rule.Queue_Developer_Name__c);
        }
        Map<String, Id> ids = new Map<String, Id>();
        // Queues are configuration, not user data: read them in system mode.
        for (Group queue : [
            SELECT Id, DeveloperName
            FROM Group
            WHERE Type = 'Queue' AND DeveloperName IN :names
            WITH SYSTEM_MODE
        ]) {
            ids.put(queue.DeveloperName, queue.Id);
        }
        return ids;
    }

    private static List<Lead_Routing_Rule__mdt> activeRules() {
        if (rulesOverride != null) {
            return rulesOverride;
        }
        return [
            SELECT DeveloperName, Lead_Source__c, Industry__c, Queue_Developer_Name__c, Sort_Order__c
            FROM Lead_Routing_Rule__mdt
            WHERE Active__c = TRUE
            ORDER BY Sort_Order__c ASC
        ];
    }
}
