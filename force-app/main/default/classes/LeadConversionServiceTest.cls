@IsTest
private class LeadConversionServiceTest {
    @IsTest
    static void convertsAQualifiedLeadAndCopiesQualificationData() {
        Lead lead = TestDataFactory.qualifiedLead('Northwind Fictional Ltd');
        insert lead;

        Test.startTest();
        LeadConversionService.Result result = LeadConversionService.convert(new List<Id>{ lead.Id })[0];
        Test.stopTest();

        Assert.isNotNull(result.accountId);
        Assert.isNotNull(result.contactId);
        Assert.isNotNull(result.opportunityId);
        Assert.isFalse(result.linkedExistingAccount);
        Opportunity opportunity = [
            SELECT Name, AccountId, Budget_Range__c, Customer_Need__c
            FROM Opportunity
            WHERE Id = :result.opportunityId
        ];
        Assert.areEqual(result.accountId, opportunity.AccountId);
        Assert.areEqual('10k-50k', opportunity.Budget_Range__c);
        Assert.areEqual('Replace spreadsheet-based quoting.', opportunity.Customer_Need__c);
        Assert.areEqual('Northwind Fictional Ltd - New Business', opportunity.Name);
    }

    @IsTest
    static void linksAnExistingAccountAndContactInsteadOfDuplicating() {
        Account account = new Account(Name = 'Globex Fictional');
        insert account;
        Contact contact = new Contact(LastName = 'Example', AccountId = account.Id, Email = 'pat@globexfictional.example');
        insert contact;
        Lead lead = TestDataFactory.qualifiedLead('Globex Fictional');
        insert lead;

        LeadConversionService.Result result = LeadConversionService.convert(new List<Id>{ lead.Id })[0];

        Assert.areEqual(account.Id, result.accountId);
        Assert.areEqual(contact.Id, result.contactId);
        Assert.isTrue(result.linkedExistingAccount);
        Assert.areEqual(1, [SELECT COUNT() FROM Account WHERE Name = 'Globex Fictional']);
        Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE AccountId = :account.Id]);
    }

    @IsTest
    static void rejectsLeadsThatAreNotQualified() {
        Lead lead = TestDataFactory.lead('Initech Fictional', 'Other', 'Technology');
        lead.Qualification_Status__c = 'Working';
        insert lead;
        try {
            LeadConversionService.convert(new List<Id>{ lead.Id });
            Assert.fail('a Working lead must not convert');
        } catch (LeadConversionService.ConversionException e) {
            Assert.isTrue(e.getMessage().contains('Only Qualified leads'), e.getMessage());
        }
        Assert.isFalse([SELECT IsConverted FROM Lead WHERE Id = :lead.Id].IsConverted);
    }

    @IsTest
    static void rejectsAlreadyConvertedLeadsAndOversizedBatches() {
        Lead lead = TestDataFactory.qualifiedLead('Umbrella Fictional');
        insert lead;
        LeadConversionService.convert(new List<Id>{ lead.Id });
        try {
            LeadConversionService.convert(new List<Id>{ lead.Id });
            Assert.fail('second conversion must fail');
        } catch (LeadConversionService.ConversionException e) {
            Assert.isTrue(e.getMessage().contains('already converted'), e.getMessage());
        }
        List<Id> tooMany = new List<Id>();
        String prefix = Schema.Lead.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix();
        for (Integer i = 0; i <= LeadConversionService.MAX_PER_CALL; i++) {
            tooMany.add(Id.valueOf(prefix + String.valueOf(i).leftPad(12, '0')));
        }
        try {
            LeadConversionService.convert(tooMany);
            Assert.fail('more than MAX_PER_CALL leads must be refused before any query');
        } catch (LeadConversionService.ConversionException e) {
            Assert.isTrue(e.getMessage().startsWith('Convert at most'), e.getMessage());
        }
        Assert.areEqual(0, LeadConversionService.convert(new List<Id>()).size());
    }

    @IsTest
    static void convertsOneHundredLeadsInOneCall() {
        List<Lead> leads = new List<Lead>();
        for (Integer i = 0; i < LeadConversionService.MAX_PER_CALL; i++) {
            leads.add(TestDataFactory.qualifiedLead('Bulk Fictional ' + i));
        }
        insert leads;
        List<Id> ids = new List<Id>(new Map<Id, Lead>(leads).keySet());

        Test.startTest();
        List<LeadConversionService.Result> results = LeadConversionService.convert(ids);
        Test.stopTest();

        Assert.areEqual(LeadConversionService.MAX_PER_CALL, results.size());
        Assert.areEqual(LeadConversionService.MAX_PER_CALL, [SELECT COUNT() FROM Lead WHERE Id IN :ids AND IsConverted = TRUE]);
        Assert.areEqual(
            LeadConversionService.MAX_PER_CALL,
            [SELECT COUNT() FROM Opportunity WHERE Budget_Range__c = '10k-50k']
        );
    }

    @IsTest
    static void queueOwnedLeadsAreConvertedToTheRunningUser() {
        Lead lead = TestDataFactory.qualifiedLead('Queued Fictional');
        lead.LeadSource = 'Web'; // routed to a queue on insert
        insert lead;
        Assert.areEqual(Group.SObjectType, [SELECT OwnerId FROM Lead WHERE Id = :lead.Id].OwnerId.getSObjectType());

        LeadConversionService.Result result = LeadConversionService.convert(new List<Id>{ lead.Id })[0];
        Assert.areEqual(UserInfo.getUserId(), [SELECT OwnerId FROM Opportunity WHERE Id = :result.opportunityId].OwnerId);
    }
}
