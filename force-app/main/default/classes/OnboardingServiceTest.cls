@IsTest
private class OnboardingServiceTest {
    private static Integer templateSize() {
        return [SELECT COUNT() FROM Onboarding_Template_Item__mdt WHERE Active__c = TRUE];
    }

    @IsTest
    static void winningADealGeneratesOneChecklistWithTemplateItems() {
        Opportunity deal = TestDataFactory.openOpportunity('Fictional onboarding deal');
        insert deal;

        Test.startTest();
        deal.StageName = 'Closed Won';
        deal.Amount = 12000;
        deal.CloseDate = Date.today();
        update deal; // the Opportunity_Won_Onboarding flow calls OnboardingService
        Test.stopTest();

        Onboarding_Checklist__c checklist = [
            SELECT OwnerId, Status__c, Items_Total__c, Opportunity_Key__c
            FROM Onboarding_Checklist__c
            WHERE Opportunity__c = :deal.Id
        ];
        Assert.areEqual(UserInfo.getUserId(), checklist.OwnerId);
        Assert.areEqual('Not Started', checklist.Status__c);
        Assert.areEqual(templateSize(), checklist.Items_Total__c);
        Assert.areEqual(String.valueOf(deal.Id), checklist.Opportunity_Key__c);
    }

    @IsTest
    static void generationIsIdempotentAndIgnoresOpenDeals() {
        Opportunity won = TestDataFactory.wonOpportunity('Fictional won deal', 1000);
        Opportunity open = TestDataFactory.openOpportunity('Fictional open deal');
        insert new List<Opportunity>{ won, open };

        Integer createdAgain = OnboardingService.generate(new Set<Id>{ won.Id, open.Id });

        Assert.areEqual(0, createdAgain, 'the flow already created the checklist for the won deal');
        Assert.areEqual(1, [SELECT COUNT() FROM Onboarding_Checklist__c WHERE Opportunity__c = :won.Id]);
        Assert.areEqual(0, [SELECT COUNT() FROM Onboarding_Checklist__c WHERE Opportunity__c = :open.Id]);
        Assert.areEqual(0, OnboardingService.generate(null));
    }

    @IsTest
    static void itemDueDatesFollowTheTemplateOffsets() {
        OnboardingService.templateOverride = new List<Onboarding_Template_Item__mdt>{
            new Onboarding_Template_Item__mdt(MasterLabel = 'Kickoff', Sequence__c = 1, Due_Offset_Days__c = 2),
            new Onboarding_Template_Item__mdt(MasterLabel = 'Review', Sequence__c = 2, Due_Offset_Days__c = 10)
        };
        Opportunity won = TestDataFactory.wonOpportunity('Fictional offsets deal', 500);
        insert won; // flow runs with the override too (same transaction)

        Onboarding_Checklist__c checklist = [
            SELECT Due_Date__c, (SELECT Name, Due_Date__c FROM Items__r ORDER BY Sequence__c)
            FROM Onboarding_Checklist__c
            WHERE Opportunity__c = :won.Id
        ];
        Assert.areEqual(Date.today().addDays(10), checklist.Due_Date__c);
        Assert.areEqual(2, checklist.Items__r.size());
        Assert.areEqual('Kickoff', checklist.Items__r[0].Name);
        Assert.areEqual(Date.today().addDays(2), checklist.Items__r[0].Due_Date__c);
    }

    @IsTest
    static void bulkWonDealsEachGetOneChecklist() {
        List<Opportunity> deals = new List<Opportunity>();
        for (Integer i = 0; i < 200; i++) {
            deals.add(TestDataFactory.wonOpportunity('Fictional bulk deal ' + i, 100 + i));
        }
        Test.startTest();
        insert deals;
        Test.stopTest();

        Assert.areEqual(200, [SELECT COUNT() FROM Onboarding_Checklist__c]);
        Assert.areEqual(200 * templateSize(), [SELECT COUNT() FROM Onboarding_Item__c]);
    }

    @IsTest
    static void invocableAcceptsFlowRequests() {
        Opportunity won = TestDataFactory.wonOpportunity('Fictional invocable deal', 900);
        insert won;
        delete [SELECT Id FROM Onboarding_Checklist__c WHERE Opportunity__c = :won.Id];

        OnboardingService.Request request = new OnboardingService.Request();
        request.opportunityId = won.Id;
        OnboardingService.generateFromFlow(new List<OnboardingService.Request>{ request, null });

        Assert.areEqual(1, [SELECT COUNT() FROM Onboarding_Checklist__c WHERE Opportunity__c = :won.Id]);
    }
}
