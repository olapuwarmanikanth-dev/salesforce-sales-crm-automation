@IsTest
private class CompanyEnrichmentQueueableTest {
    private class EnrichmentMock implements HttpCalloutMock {
        private final Integer status;
        private final String body;
        public List<String> endpoints = new List<String>();

        EnrichmentMock(Integer status, String body) {
            this.status = status;
            this.body = body;
        }

        public HttpResponse respond(HttpRequest request) {
            endpoints.add(request.getEndpoint());
            HttpResponse response = new HttpResponse();
            response.setStatusCode(status);
            response.setBody(body);
            return response;
        }
    }

    private static void enable() {
        insert new CRM_Settings__c(SetupOwnerId = UserInfo.getOrganizationId(), Enrichment_Enabled__c = true);
    }

    private static Lead withWebsite(String company, String website) {
        Lead lead = TestDataFactory.lead(company, 'Other', 'Technology');
        lead.Website = website;
        return lead;
    }

    @IsTest
    static void enrichesNewLeadsThroughTheNamedCredential() {
        enable();
        EnrichmentMock mock = new EnrichmentMock(200, '{"employees": 120}');
        Test.setMock(HttpCalloutMock.class, mock);
        Lead lead = withWebsite('Acme Fictional', 'https://www.acme-fictional.example/about');

        Test.startTest();
        insert lead;
        Assert.areEqual('Pending', [SELECT Enrichment_Status__c FROM Lead WHERE Id = :lead.Id].Enrichment_Status__c);
        Test.stopTest();

        Lead enriched = [SELECT NumberOfEmployees, Enrichment_Status__c FROM Lead WHERE Id = :lead.Id];
        Assert.areEqual('Enriched', enriched.Enrichment_Status__c);
        Assert.areEqual(120, enriched.NumberOfEmployees);
        Assert.areEqual('callout:Company_Enrichment/v1/companies?domain=acme-fictional.example', mock.endpoints[0]);
    }

    @IsTest
    static void serverErrorsMarkTheLeadFailed() {
        enable();
        Test.setMock(HttpCalloutMock.class, new EnrichmentMock(500, 'oops'));
        Lead lead = withWebsite('Broken Fictional', 'broken-fictional.example');
        Test.startTest();
        insert lead;
        Test.stopTest();
        Assert.areEqual('Failed', [SELECT Enrichment_Status__c FROM Lead WHERE Id = :lead.Id].Enrichment_Status__c);
    }

    @IsTest
    static void malformedResponsesMarkTheLeadFailed() {
        Test.setMock(HttpCalloutMock.class, new EnrichmentMock(200, '{"employees": {"nested": true}}'));
        Lead result = CompanyEnrichmentQueueable.enrich(new Lead(Website = 'odd-fictional.example'));
        Assert.areEqual('Failed', result.Enrichment_Status__c);
        Test.setMock(HttpCalloutMock.class, new EnrichmentMock(200, 'not json'));
        Assert.areEqual('Failed', CompanyEnrichmentQueueable.enrich(new Lead(Website = 'odd-fictional.example')).Enrichment_Status__c);
    }

    @IsTest
    static void disabledByDefaultSoNoJobIsQueued() {
        Lead lead = withWebsite('Quiet Fictional', 'quiet-fictional.example');
        Test.startTest();
        insert lead;
        Test.stopTest();
        Assert.areEqual('Not Requested', [SELECT Enrichment_Status__c FROM Lead WHERE Id = :lead.Id].Enrichment_Status__c);
        Assert.areEqual(0, [SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'CompanyEnrichmentQueueable']);
    }

    @IsTest
    static void websitesAreReducedToAValidDomainOrRejected() {
        Assert.areEqual('acme.example', CompanyEnrichmentQueueable.domainOf('HTTPS://WWW.Acme.example:443/x?y=1'));
        Assert.isNull(CompanyEnrichmentQueueable.domainOf('not a website'));
        Assert.isNull(CompanyEnrichmentQueueable.domainOf(''));
        Assert.areEqual('Failed', CompanyEnrichmentQueueable.enrich(new Lead(Website = 'javascript:alert(1)')).Enrichment_Status__c);
    }

    private class CrashedJob implements FinalizerContext {
        private final ParentJobResult result;

        CrashedJob(ParentJobResult result) {
            this.result = result;
        }

        public Id getAsyncApexJobId() {
            return null;
        }

        public String getRequestId() {
            return 'test-request';
        }

        public ParentJobResult getResult() {
            return result;
        }

        public Exception getException() {
            return result == ParentJobResult.UNHANDLED_EXCEPTION ? new LimitsTestException('simulated crash') : null;
        }
    }

    private class LimitsTestException extends Exception {
    }

    @IsTest
    static void finalizerMarksPendingLeadsFailedOnlyWhenTheJobCrashed() {
        Lead lead = withWebsite('Fictional Crash Co', 'crash.example.com');
        insert lead;
        lead.Enrichment_Status__c = 'Pending';
        update lead;
        List<Id> ids = new List<Id>{ lead.Id };

        new CompanyEnrichmentQueueable.MarkFailedOnCrash(ids).execute(new CrashedJob(ParentJobResult.SUCCESS));
        Assert.areEqual('Pending', [SELECT Enrichment_Status__c FROM Lead WHERE Id = :lead.Id].Enrichment_Status__c);

        new CompanyEnrichmentQueueable.MarkFailedOnCrash(ids)
            .execute(new CrashedJob(ParentJobResult.UNHANDLED_EXCEPTION));
        Assert.areEqual('Failed', [SELECT Enrichment_Status__c FROM Lead WHERE Id = :lead.Id].Enrichment_Status__c);
    }
}
