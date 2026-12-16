@IsTest
private class SalesWorkspaceControllerTest {
    @TestSetup
    static void setup() {
        Lead qualified = TestDataFactory.qualifiedLead('Contoso 100% Fictional');
        Lead working = TestDataFactory.lead('Fabrikam Fictional', 'Other', 'Technology');
        working.Qualification_Status__c = 'Working';
        insert new List<Lead>{ qualified, working };
        Opportunity analysis = TestDataFactory.openOpportunity('Contoso expansion');
        analysis.StageName = 'Needs Analysis';
        analysis.NextStep = 'Demo';
        analysis.Next_Step_Due__c = Date.today().addDays(-1); // overdue next step
        insert new List<Opportunity>{
            analysis,
            TestDataFactory.openOpportunity('Fabrikam renewal'),
            TestDataFactory.wonOpportunity('Fabrikam closed', 100)
        };
    }

    @IsTest
    static void searchesLeadsByTermAndStatusWithPaging() {
        SalesWorkspaceController.LeadPage all = SalesWorkspaceController.searchLeads(null, null, false, 1, 0);
        Assert.areEqual(2, all.total);
        Assert.areEqual(1, all.records.size(), 'page size applies');

        SalesWorkspaceController.LeadPage qualified = SalesWorkspaceController.searchLeads(null, 'Qualified', true, 20, 0);
        Assert.areEqual(1, qualified.total);
        Assert.areEqual('Contoso 100% Fictional', qualified.records[0].company);
        Assert.areEqual('10k-50k', qualified.records[0].budgetRange);

        // '%' is matched literally, not as a wildcard.
        SalesWorkspaceController.LeadPage percent = SalesWorkspaceController.searchLeads('100%', null, false, 20, 0);
        Assert.areEqual(1, percent.total);
        Assert.areEqual(0, SalesWorkspaceController.searchLeads('_abrikam', null, false, 20, 0).total);
    }

    @IsTest
    static void searchesOpportunitiesAndFlagsOverdueOnes() {
        SalesWorkspaceController.OpportunityPage open = SalesWorkspaceController.searchOpportunities(null, null, false, false, 20, 0);
        Assert.areEqual(2, open.total, 'closed deals are hidden unless requested');
        SalesWorkspaceController.OpportunityPage withClosed = SalesWorkspaceController.searchOpportunities('Fabrikam', null, true, true, 20, 0);
        Assert.areEqual(2, withClosed.total);
        SalesWorkspaceController.OpportunityPage analysis = SalesWorkspaceController.searchOpportunities(null, 'Needs Analysis', false, false, 20, 0);
        Assert.areEqual(1, analysis.total);
        Assert.isTrue(analysis.records[0].isOverdue);
    }

    @IsTest
    static void convertReturnsIdsOrAReadableError() {
        Lead qualified = [SELECT Id FROM Lead WHERE Company = 'Contoso 100% Fictional'];
        LeadConversionService.Result result = SalesWorkspaceController.convertLead(qualified.Id);
        Assert.isNotNull(result.opportunityId);

        Lead working = [SELECT Id FROM Lead WHERE Company = 'Fabrikam Fictional'];
        try {
            SalesWorkspaceController.convertLead(working.Id);
            Assert.fail('Working leads cannot convert');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('Only Qualified leads'), e.getMessage());
        }
    }

    @IsTest
    static void filterOptionsComeFromPicklists() {
        Map<String, List<String>> options = SalesWorkspaceController.getFilterOptions();
        Assert.isTrue(options.get('qualificationStatuses').contains('Qualified'));
        Assert.isTrue(options.get('stages').contains('Closed Won'));
    }

    @IsTest
    static void pagingInputsAreClamped() {
        Assert.areEqual(20, SalesWorkspaceController.clamp(null, 1, 50, 20));
        Assert.areEqual(50, SalesWorkspaceController.clamp(5000, 1, 50, 20));
        Assert.areEqual(0, SalesWorkspaceController.clamp(-3, 0, 2000, 0));
        Assert.areEqual('a\\%b\\_c\\\\', SalesWorkspaceController.escapeLike('a%b_c\\'));
    }

    @IsTest
    static void usersWithoutLeadAccessGetAnErrorNotData() {
        User noAccess = TestDataFactory.insertUser('noaccess', 'Minimum Access - Salesforce', null, new List<String>());
        System.runAs(noAccess) {
            try {
                SalesWorkspaceController.searchLeads(null, null, false, 20, 0);
                Assert.fail('USER_MODE must refuse a user without Lead access');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('do not have access'), e.getMessage());
            }
        }
    }
}
