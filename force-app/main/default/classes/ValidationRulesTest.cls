@IsTest
private class ValidationRulesTest {
    private static String errorOf(SObject record) {
        Database.SaveResult result = Database.insert(record, false);
        return result.isSuccess() ? null : result.getErrors()[0].getMessage();
    }

    @IsTest
    static void wonOpportunitiesNeedAPositiveAmount() {
        Opportunity noAmount = TestDataFactory.wonOpportunity('Won without amount', null);
        Assert.areEqual('A Closed Won opportunity needs an Amount greater than zero.', errorOf(noAmount));
        Assert.isNull(errorOf(TestDataFactory.wonOpportunity('Won with amount', 5000)));
    }

    @IsTest
    static void amountsCannotBeNegative() {
        Opportunity negative = TestDataFactory.openOpportunity('Negative');
        negative.Amount = -1;
        Assert.areEqual('Amount cannot be negative.', errorOf(negative));
    }

    @IsTest
    static void openOpportunitiesCannotCloseInThePast() {
        Opportunity past = TestDataFactory.openOpportunity('Past close date');
        past.CloseDate = Date.today().addDays(-1);
        Assert.isTrue(errorOf(past).startsWith('An open opportunity cannot have a close date in the past'));
    }

    @IsTest
    static void lostOpportunitiesNeedAReason() {
        Opportunity lost = new Opportunity(Name = 'Lost', StageName = 'Closed Lost', CloseDate = Date.today());
        Assert.areEqual('Choose a Loss Reason before closing the opportunity as lost.', errorOf(lost));
        lost.Loss_Reason__c = 'Price';
        Assert.isNull(errorOf(lost));
    }

    @IsTest
    static void laterStagesNeedANextStepWithADate() {
        Opportunity analysis = TestDataFactory.openOpportunity('Needs analysis');
        analysis.StageName = 'Needs Analysis';
        Assert.areEqual(
            'After Qualification, an open opportunity needs a Next Step and a Next Step Due date.',
            errorOf(analysis)
        );
        analysis.NextStep = 'Discovery call';
        analysis.Next_Step_Due__c = Date.today().addDays(3);
        Assert.isNull(errorOf(analysis));
    }

    @IsTest
    static void qualifiedLeadsNeedIndustryBudgetAndNeed() {
        Lead lead = TestDataFactory.lead('Half Qualified Fictional', 'Other', 'Technology');
        lead.Qualification_Status__c = 'Qualified';
        Assert.areEqual('To mark a lead Qualified, fill in Industry, Budget Range and Customer Need.', errorOf(lead));
        Assert.isNull(errorOf(TestDataFactory.qualifiedLead('Fully Qualified Fictional')));
    }

    @IsTest
    static void disqualifiedLeadsNeedAReason() {
        Lead lead = TestDataFactory.lead('Disqualified Fictional', 'Other', 'Technology');
        lead.Qualification_Status__c = 'Disqualified';
        Assert.areEqual('Choose a Disqualification Reason when disqualifying a lead.', errorOf(lead));
        lead.Disqualification_Reason__c = 'No budget';
        Assert.isNull(errorOf(lead));
    }
}
