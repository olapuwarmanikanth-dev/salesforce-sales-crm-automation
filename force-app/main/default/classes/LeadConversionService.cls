/**
 * Converts qualified leads. Links to an existing Account with the same name, and to an existing
 * Contact with the same email under that account, instead of creating duplicates.
 * Runs with the caller's sharing; object permissions are checked before converting.
 * Bulk-safe: a fixed number of queries for up to MAX_PER_CALL leads (the convertLead limit).
 */
public with sharing class LeadConversionService {
    public static final Integer MAX_PER_CALL = 100;
    public static final String QUALIFIED = 'Qualified';

    public class ConversionException extends Exception {
    }

    public class Result {
        @AuraEnabled
        public Id leadId;
        @AuraEnabled
        public Id accountId;
        @AuraEnabled
        public Id contactId;
        @AuraEnabled
        public Id opportunityId;
        @AuraEnabled
        public Boolean linkedExistingAccount;
    }

    public static List<Result> convert(List<Id> leadIds) {
        Set<Id> uniqueIds = new Set<Id>(leadIds == null ? new List<Id>() : leadIds);
        if (uniqueIds.isEmpty()) {
            return new List<Result>();
        }
        if (uniqueIds.size() > MAX_PER_CALL) {
            throw new ConversionException('Convert at most ' + MAX_PER_CALL + ' leads at a time.');
        }
        requireConvertPermissions();

        List<Lead> leads = [
            SELECT Id, Company, Email, IsConverted, OwnerId, Qualification_Status__c
            FROM Lead
            WHERE Id IN :uniqueIds
            WITH USER_MODE
        ];
        if (leads.size() != uniqueIds.size()) {
            throw new ConversionException('One or more leads were not found or are not visible to you.');
        }
        Set<String> companies = new Set<String>();
        Set<String> emails = new Set<String>();
        for (Lead lead : leads) {
            if (lead.IsConverted) {
                throw new ConversionException(lead.Company + ' is already converted.');
            }
            if (lead.Qualification_Status__c != QUALIFIED) {
                throw new ConversionException('Only Qualified leads can be converted (' + lead.Company + ').');
            }
            companies.add(lead.Company);
            if (String.isNotBlank(lead.Email)) {
                emails.add(lead.Email);
            }
        }

        Map<String, Id> accountByName = existingAccounts(companies);
        Map<String, Id> contactByKey = existingContacts(accountByName.values(), emails);
        String convertedStatus = [
            SELECT MasterLabel
            FROM LeadStatus
            WHERE IsConverted = TRUE
            ORDER BY SortOrder ASC
            LIMIT 1
        ]
        .MasterLabel;

        List<Database.LeadConvert> requests = new List<Database.LeadConvert>();
        for (Lead lead : leads) {
            Database.LeadConvert request = new Database.LeadConvert();
            request.setLeadId(lead.Id);
            request.setConvertedStatus(convertedStatus);
            request.setOpportunityName((lead.Company + ' - New Business').left(120));
            if (lead.OwnerId.getSObjectType() == Group.SObjectType) {
                // Records created by conversion must be owned by a user, not a queue.
                request.setOwnerId(UserInfo.getUserId());
            }
            Id accountId = accountByName.get(lead.Company.toLowerCase());
            if (accountId != null) {
                request.setAccountId(accountId);
                if (String.isNotBlank(lead.Email)) {
                    Id contactId = contactByKey.get(contactKey(accountId, lead.Email));
                    if (contactId != null) {
                        request.setContactId(contactId);
                    }
                }
            }
            requests.add(request);
        }

        Set<Id> existingAccountIds = new Set<Id>(accountByName.values());
        List<Result> results = new List<Result>();
        for (Database.LeadConvertResult converted : Database.convertLead(requests, true)) {
            Result result = new Result();
            result.leadId = converted.getLeadId();
            result.accountId = converted.getAccountId();
            result.contactId = converted.getContactId();
            result.opportunityId = converted.getOpportunityId();
            result.linkedExistingAccount = existingAccountIds.contains(converted.getAccountId());
            results.add(result);
        }
        return results;
    }

    /** Called from the Lead trigger after conversion: keeps the qualification data with the deal. */
    public static void copyQualificationToOpportunities(List<Lead> convertedLeads) {
        if (convertedLeads == null || convertedLeads.isEmpty()) {
            return;
        }
        List<Opportunity> updates = new List<Opportunity>();
        for (Lead lead : convertedLeads) {
            updates.add(
                new Opportunity(
                    Id = lead.ConvertedOpportunityId,
                    Budget_Range__c = lead.Budget_Range__c,
                    Customer_Need__c = lead.Need__c
                )
            );
        }
        // Trigger context: the converting user has just created these opportunities.
        update updates;
    }

    private static void requireConvertPermissions() {
        if (
            !Schema.SObjectType.Lead.isUpdateable() ||
            !Schema.SObjectType.Account.isCreateable() ||
            !Schema.SObjectType.Contact.isCreateable() ||
            !Schema.SObjectType.Opportunity.isCreateable()
        ) {
            throw new ConversionException('You do not have permission to convert leads.');
        }
    }

    private static Map<String, Id> existingAccounts(Set<String> companies) {
        Map<String, Id> byName = new Map<String, Id>();
        for (Account account : [
            SELECT Id, Name
            FROM Account
            WHERE Name IN :companies
            WITH USER_MODE
            ORDER BY CreatedDate ASC
        ]) {
            String key = account.Name.toLowerCase();
            if (!byName.containsKey(key)) {
                byName.put(key, account.Id);
            }
        }
        return byName;
    }

    private static Map<String, Id> existingContacts(List<Id> accountIds, Set<String> emails) {
        Map<String, Id> byKey = new Map<String, Id>();
        if (accountIds.isEmpty() || emails.isEmpty()) {
            return byKey;
        }
        for (Contact contact : [
            SELECT Id, AccountId, Email
            FROM Contact
            WHERE AccountId IN :accountIds AND Email IN :emails
            WITH USER_MODE
        ]) {
            byKey.put(contactKey(contact.AccountId, contact.Email), contact.Id);
        }
        return byKey;
    }

    private static String contactKey(Id accountId, String email) {
        return accountId + '|' + email.toLowerCase();
    }
}
