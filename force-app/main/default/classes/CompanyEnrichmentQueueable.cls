/**
 * Optional enrichment of new leads from an external company-data API, called through the
 * Company_Enrichment named credential (the API key lives in the external credential, set in
 * Setup after deployment, never in code or Git). Off unless CRM_Settings__c.Enrichment_Enabled__c.
 */
public with sharing class CompanyEnrichmentQueueable implements Queueable, Database.AllowsCallouts {
    @TestVisible
    private static final Integer MAX_CALLOUTS_PER_JOB = 50;
    private static final Pattern DOMAIN = Pattern.compile('^[a-z0-9-]+(\\.[a-z0-9-]+)*\\.[a-z]{2,}$');

    private final List<Id> leadIds;

    public CompanyEnrichmentQueueable(List<Id> leadIds) {
        this.leadIds = leadIds;
    }

    public static Boolean isEnabled() {
        CRM_Settings__c settings = CRM_Settings__c.getInstance();
        return settings != null && settings.Enrichment_Enabled__c == true;
    }

    /** before insert: leads with a website get status Pending when enrichment is on. */
    public static void markPending(List<Lead> leads) {
        if (!isEnabled()) {
            return;
        }
        for (Lead lead : leads) {
            if (String.isNotBlank(lead.Website)) {
                lead.Enrichment_Status__c = 'Pending';
            }
        }
    }

    /** after insert: one queueable job per MAX_CALLOUTS_PER_JOB leads. */
    public static void enqueueFor(List<Lead> leads) {
        if (!isEnabled() || System.isBatch() || System.isFuture() || System.isQueueable()) {
            return;
        }
        List<Id> chunk = new List<Id>();
        List<List<Id>> chunks = new List<List<Id>>();
        for (Lead lead : leads) {
            if (lead.Enrichment_Status__c != 'Pending') {
                continue;
            }
            chunk.add(lead.Id);
            if (chunk.size() == MAX_CALLOUTS_PER_JOB) {
                chunks.add(chunk);
                chunk = new List<Id>();
            }
        }
        if (!chunk.isEmpty()) {
            chunks.add(chunk);
        }
        Integer room = Limits.getLimitQueueableJobs() - Limits.getQueueableJobs();
        for (Integer i = 0; i < chunks.size() && i < room; i++) {
            // Bounded by the remaining Queueable limit; one job per 50 leads keeps each job under the callout limit.
            System.enqueueJob(new CompanyEnrichmentQueueable(chunks[i])); // NOPMD OperationWithLimitsInLoop
        }
    }

    public void execute(QueueableContext context) {
        System.attachFinalizer(new MarkFailedOnCrash(leadIds));
        List<Lead> updates = new List<Lead>();
        for (Lead lead : [SELECT Id, Website FROM Lead WHERE Id IN :leadIds WITH SYSTEM_MODE]) {
            updates.add(enrich(lead));
        }
        Database.update(updates, false, AccessLevel.SYSTEM_MODE);
    }

    @TestVisible
    private static Lead enrich(Lead lead) {
        Lead result = new Lead(Id = lead.Id, Enrichment_Status__c = 'Failed');
        String domain = domainOf(lead.Website);
        if (domain == null) {
            return result;
        }
        HttpRequest request = new HttpRequest();
        request.setEndpoint('callout:Company_Enrichment/v1/companies?domain=' + EncodingUtil.urlEncode(domain, 'UTF-8'));
        request.setMethod('GET');
        request.setTimeout(10000);
        try {
            HttpResponse response = new Http().send(request);
            if (response.getStatusCode() != 200) {
                return result;
            }
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            Object employees = body.get('employees');
            if (employees != null) {
                result.NumberOfEmployees = Decimal.valueOf(String.valueOf(employees)).intValue();
            }
            result.Enrichment_Status__c = 'Enriched';
        } catch (CalloutException e) {
            System.debug(LoggingLevel.WARN, 'Enrichment callout failed: ' + e.getMessage());
        } catch (JSONException e) {
            System.debug(LoggingLevel.WARN, 'Enrichment response was not JSON');
        } catch (TypeException e) {
            System.debug(LoggingLevel.WARN, 'Enrichment response had an unexpected shape');
        }
        return result;
    }

    @TestVisible
    private static String domainOf(String website) {
        if (String.isBlank(website)) {
            return null;
        }
        String host = website.trim().toLowerCase().removeStart('https://').removeStart('http://');
        host = host.substringBefore('/').substringBefore('?').substringBefore(':').removeStart('www.');
        return DOMAIN.matcher(host).matches() ? host : null;
    }

    /**
     * Runs after the job. If the job died with an unhandled exception (for example a limit),
     * leads still Pending are marked Failed so they are not left waiting forever.
     */
    public with sharing class MarkFailedOnCrash implements Finalizer {
        private final List<Id> leadIds;

        public MarkFailedOnCrash(List<Id> leadIds) {
            this.leadIds = leadIds;
        }

        public void execute(FinalizerContext context) {
            if (context.getResult() != ParentJobResult.UNHANDLED_EXCEPTION) {
                return;
            }
            List<Lead> stuck = [
                SELECT Id
                FROM Lead
                WHERE Id IN :leadIds AND Enrichment_Status__c = 'Pending'
                WITH SYSTEM_MODE
            ];
            for (Lead lead : stuck) {
                lead.Enrichment_Status__c = 'Failed';
            }
            Database.update(stuck, false, AccessLevel.SYSTEM_MODE);
        }
    }
}
