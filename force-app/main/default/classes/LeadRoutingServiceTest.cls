@IsTest
private class LeadRoutingServiceTest {
    @IsTest
    static void routesBulkWebTechnologyLeadsToTheTechnologyQueue() {
        List<Lead> leads = new List<Lead>();
        for (Integer i = 0; i < 200; i++) {
            leads.add(TestDataFactory.lead('Fictional Tech ' + i, 'Web', 'Technology'));
        }
        Test.startTest();
        insert leads;
        Integer queriesUsed = Limits.getQueries();
        Test.stopTest();

        Id technologyQueue = TestDataFactory.queueId('Inbound_Technology');
        for (Lead routed : [SELECT OwnerId, Routing_Rule__c FROM Lead WHERE Id IN :leads]) {
            Assert.areEqual(technologyQueue, routed.OwnerId, 'Web + Technology goes to the technology queue');
            Assert.areEqual('Web_Technology', routed.Routing_Rule__c);
        }
        Assert.isTrue(queriesUsed < 20, 'query count must not grow with the number of leads: ' + queriesUsed);
    }

    @IsTest
    static void webLeadsInOtherIndustriesFallThroughToTheGeneralQueue() {
        Lead lead = TestDataFactory.lead('Fictional Farms', 'Web', 'Agriculture');
        insert lead;
        Lead routed = [SELECT OwnerId, Routing_Rule__c FROM Lead WHERE Id = :lead.Id];
        Assert.areEqual(TestDataFactory.queueId('Inbound_General'), routed.OwnerId);
        Assert.areEqual('Web_Any_Industry', routed.Routing_Rule__c);
    }

    @IsTest
    static void leadsWithoutAMatchingRuleKeepTheirOwner() {
        Lead lead = TestDataFactory.lead('Fictional Referral Co', 'Other', 'Technology');
        insert lead;
        Lead stored = [SELECT OwnerId, Routing_Rule__c FROM Lead WHERE Id = :lead.Id];
        Assert.areEqual(UserInfo.getUserId(), stored.OwnerId);
        Assert.isNull(stored.Routing_Rule__c);
    }

    @IsTest
    static void firstMatchingRuleWinsAndMissingQueuesAreSkipped() {
        LeadRoutingService.rulesOverride = new List<Lead_Routing_Rule__mdt>{
            new Lead_Routing_Rule__mdt(
                DeveloperName = 'Missing_Queue',
                Lead_Source__c = 'Web',
                Queue_Developer_Name__c = 'Does_Not_Exist'
            ),
            new Lead_Routing_Rule__mdt(
                DeveloperName = 'General',
                Lead_Source__c = 'Web',
                Queue_Developer_Name__c = 'Inbound_General'
            ),
            new Lead_Routing_Rule__mdt(
                DeveloperName = 'Too_Late',
                Lead_Source__c = 'Web',
                Queue_Developer_Name__c = 'Inbound_Technology'
            )
        };
        Lead lead = TestDataFactory.lead('Fictional Order Co', 'Web', 'Technology');
        LeadRoutingService.assign(new List<Lead>{ lead });
        Assert.areEqual(TestDataFactory.queueId('Inbound_General'), lead.OwnerId);
        Assert.areEqual('General', lead.Routing_Rule__c);
    }

    @IsTest
    static void matchingRequiresSourceAndOptionalIndustry() {
        Lead_Routing_Rule__mdt anyIndustry = new Lead_Routing_Rule__mdt(Lead_Source__c = 'Web');
        Lead_Routing_Rule__mdt techOnly = new Lead_Routing_Rule__mdt(Lead_Source__c = 'Web', Industry__c = 'Technology');
        Lead_Routing_Rule__mdt noSource = new Lead_Routing_Rule__mdt();
        Lead lead = TestDataFactory.lead('Fictional Bank', 'Web', 'Banking');
        Assert.isTrue(LeadRoutingService.matches(anyIndustry, lead));
        Assert.isFalse(LeadRoutingService.matches(techOnly, lead));
        Assert.isFalse(LeadRoutingService.matches(noSource, lead), 'a rule without a source never matches');
    }

    @IsTest
    static void bypassingTheHandlerSkipsRouting() {
        TriggerHandler.bypass(LeadTriggerHandler.NAME);
        Lead lead = TestDataFactory.lead('Fictional Import Co', 'Web', 'Technology');
        insert lead;
        TriggerHandler.clearBypass(LeadTriggerHandler.NAME);
        Assert.areEqual(UserInfo.getUserId(), [SELECT OwnerId FROM Lead WHERE Id = :lead.Id].OwnerId);
        Assert.isFalse(TriggerHandler.isBypassed(LeadTriggerHandler.NAME));
    }
}
