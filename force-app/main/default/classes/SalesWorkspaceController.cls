/**
 * Apex for the salesWorkspace LWC. Every query runs in USER_MODE, so the signed-in user's
 * object, field and record access apply: the workspace never shows data the user could not
 * see in the standard UI. Search terms are bound variables with LIKE wildcards escaped.
 */
public with sharing class SalesWorkspaceController {
    private static final Integer DEFAULT_PAGE_SIZE = 20;
    private static final Integer MAX_PAGE_SIZE = 50;
    private static final Integer MAX_OFFSET = 2000; // SOQL OFFSET limit

    public class LeadRow {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String company;
        @AuraEnabled
        public String email;
        @AuraEnabled
        public String leadSource;
        @AuraEnabled
        public String industry;
        @AuraEnabled
        public String qualificationStatus;
        @AuraEnabled
        public String budgetRange;
        @AuraEnabled
        public String ownerName;
        @AuraEnabled
        public Datetime createdDate;
    }

    public class OpportunityRow {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String accountName;
        @AuraEnabled
        public String stageName;
        @AuraEnabled
        public Decimal amount;
        @AuraEnabled
        public Date closeDate;
        @AuraEnabled
        public Decimal probability;
        @AuraEnabled
        public String nextStep;
        @AuraEnabled
        public Date nextStepDue;
        @AuraEnabled
        public String ownerName;
        @AuraEnabled
        public Boolean isClosed;
        @AuraEnabled
        public Boolean isOverdue;
    }

    public class LeadPage {
        @AuraEnabled
        public List<LeadRow> records = new List<LeadRow>();
        @AuraEnabled
        public Integer total = 0;
    }

    public class OpportunityPage {
        @AuraEnabled
        public List<OpportunityRow> records = new List<OpportunityRow>();
        @AuraEnabled
        public Integer total = 0;
    }

    @AuraEnabled
    public static LeadPage searchLeads(
        String searchTerm,
        String status,
        Boolean mineOnly,
        Integer pageSize,
        Integer pageOffset
    ) {
        Map<String, Object> binds = new Map<String, Object>();
        List<String> conditions = new List<String>{ 'IsConverted = false' };
        if (String.isNotBlank(searchTerm)) {
            binds.put('term', '%' + escapeLike(searchTerm.trim()) + '%');
            conditions.add('(Name LIKE :term OR Company LIKE :term OR Email LIKE :term)');
        }
        if (String.isNotBlank(status)) {
            binds.put('status', status);
            conditions.add('Qualification_Status__c = :status');
        }
        if (mineOnly == true) {
            binds.put('me', UserInfo.getUserId());
            conditions.add('OwnerId = :me');
        }
        String whereClause = ' WHERE ' + String.join(conditions, ' AND ');
        try {
            LeadPage page = new LeadPage();
            page.total = Database.countQueryWithBinds('SELECT COUNT() FROM Lead' + whereClause, binds, AccessLevel.USER_MODE);
            Map<String, Object> pageBinds = withPaging(binds, pageSize, pageOffset);
            List<Lead> leads = Database.queryWithBinds(
                'SELECT Id, Name, Company, Email, LeadSource, Industry, Qualification_Status__c, Budget_Range__c, ' +
                    'Owner.Name, CreatedDate FROM Lead' +
                    whereClause +
                    ' ORDER BY CreatedDate DESC, Id DESC LIMIT :pageSize OFFSET :pageOffset',
                pageBinds,
                AccessLevel.USER_MODE
            );
            for (Lead lead : leads) {
                LeadRow row = new LeadRow();
                row.id = lead.Id;
                row.name = lead.Name;
                row.company = lead.Company;
                row.email = lead.Email;
                row.leadSource = lead.LeadSource;
                row.industry = lead.Industry;
                row.qualificationStatus = lead.Qualification_Status__c;
                row.budgetRange = lead.Budget_Range__c;
                row.ownerName = lead.Owner?.Name;
                row.createdDate = lead.CreatedDate;
                page.records.add(row);
            }
            return page;
        } catch (QueryException e) {
            throw handled('You do not have access to leads, or a filter is invalid.');
        }
    }

    @AuraEnabled
    public static OpportunityPage searchOpportunities(
        String searchTerm,
        String stage,
        Boolean mineOnly,
        Boolean includeClosed,
        Integer pageSize,
        Integer pageOffset
    ) {
        Map<String, Object> binds = new Map<String, Object>();
        List<String> conditions = new List<String>();
        if (includeClosed != true) {
            conditions.add('IsClosed = false');
        }
        if (String.isNotBlank(searchTerm)) {
            binds.put('term', '%' + escapeLike(searchTerm.trim()) + '%');
            conditions.add('(Name LIKE :term OR Account.Name LIKE :term)');
        }
        if (String.isNotBlank(stage)) {
            binds.put('stage', stage);
            conditions.add('StageName = :stage');
        }
        if (mineOnly == true) {
            binds.put('me', UserInfo.getUserId());
            conditions.add('OwnerId = :me');
        }
        String whereClause = conditions.isEmpty() ? '' : ' WHERE ' + String.join(conditions, ' AND ');
        try {
            OpportunityPage page = new OpportunityPage();
            page.total = Database.countQueryWithBinds(
                'SELECT COUNT() FROM Opportunity' + whereClause,
                binds,
                AccessLevel.USER_MODE
            );
            List<Opportunity> opportunities = Database.queryWithBinds(
                'SELECT Id, Name, Account.Name, StageName, Amount, CloseDate, Probability, NextStep, ' +
                    'Next_Step_Due__c, Owner.Name, IsClosed FROM Opportunity' +
                    whereClause +
                    ' ORDER BY CloseDate ASC, Id ASC LIMIT :pageSize OFFSET :pageOffset',
                withPaging(binds, pageSize, pageOffset),
                AccessLevel.USER_MODE
            );
            Date today = Date.today();
            for (Opportunity opportunity : opportunities) {
                OpportunityRow row = new OpportunityRow();
                row.id = opportunity.Id;
                row.name = opportunity.Name;
                row.accountName = opportunity.Account?.Name;
                row.stageName = opportunity.StageName;
                row.amount = opportunity.Amount;
                row.closeDate = opportunity.CloseDate;
                row.probability = opportunity.Probability;
                row.nextStep = opportunity.NextStep;
                row.nextStepDue = opportunity.Next_Step_Due__c;
                row.ownerName = opportunity.Owner?.Name;
                row.isClosed = opportunity.IsClosed;
                row.isOverdue =
                    !opportunity.IsClosed &&
                    (opportunity.CloseDate < today ||
                    (opportunity.Next_Step_Due__c != null && opportunity.Next_Step_Due__c < today));
                page.records.add(row);
            }
            return page;
        } catch (QueryException e) {
            throw handled('You do not have access to opportunities, or a filter is invalid.');
        }
    }

    @AuraEnabled
    public static LeadConversionService.Result convertLead(Id leadId) {
        try {
            return LeadConversionService.convert(new List<Id>{ leadId })[0];
        } catch (LeadConversionService.ConversionException e) {
            throw handled(e.getMessage());
        } catch (DmlException e) {
            throw handled(e.getDmlMessage(0));
        }
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, List<String>> getFilterOptions() {
        return new Map<String, List<String>>{
            'qualificationStatuses' => activeValues(Lead.Qualification_Status__c.getDescribe()),
            'stages' => activeValues(Opportunity.StageName.getDescribe())
        };
    }

    private static List<String> activeValues(Schema.DescribeFieldResult field) {
        List<String> values = new List<String>();
        for (Schema.PicklistEntry entry : field.getPicklistValues()) {
            if (entry.isActive()) {
                values.add(entry.getValue());
            }
        }
        return values;
    }

    private static Map<String, Object> withPaging(Map<String, Object> binds, Integer pageSize, Integer pageOffset) {
        Map<String, Object> paged = new Map<String, Object>(binds);
        paged.put('pageSize', clamp(pageSize, 1, MAX_PAGE_SIZE, DEFAULT_PAGE_SIZE));
        paged.put('pageOffset', clamp(pageOffset, 0, MAX_OFFSET, 0));
        return paged;
    }

    @TestVisible
    private static Integer clamp(Integer value, Integer low, Integer high, Integer fallback) {
        if (value == null) {
            return fallback;
        }
        return Math.min(Math.max(value, low), high);
    }

    @TestVisible
    private static String escapeLike(String value) {
        return value.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_');
    }

    private static AuraHandledException handled(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}
