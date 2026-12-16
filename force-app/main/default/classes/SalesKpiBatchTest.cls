@IsTest
private class SalesKpiBatchTest {
    @IsTest
    static void buildsTheMonthlySnapshotAndIsIdempotent() {
        User rep = TestDataFactory.insertUser('kpirep', 'Standard User', 'Sales_Rep', new List<String>{ 'Sales_Rep' });
        Opportunity won = TestDataFactory.wonOpportunity('Fictional KPI win', 1000);
        won.OwnerId = rep.Id;
        Opportunity open = TestDataFactory.openOpportunity('Fictional KPI open');
        open.OwnerId = rep.Id;
        insert new List<Opportunity>{ won, open };
        insert new List<Task>{
            new Task(Subject = 'Done call', OwnerId = rep.Id, Status = 'Completed', ActivityDate = Date.today()),
            new Task(Subject = 'Late follow-up', OwnerId = rep.Id, Status = 'Not Started', ActivityDate = Date.today().addDays(-3))
        };

        Test.startTest();
        Database.executeBatch(new SalesKpiBatch(Date.today(), new Set<Id>{ rep.Id }), 200);
        Test.stopTest();

        Sales_Activity_KPI__c kpi = [
            SELECT OwnerId, Sales_Rep__c, Period_Start__c, Opportunities_Won__c, Won_Amount__c,
                Opportunities_Created__c, Tasks_Completed__c, Overdue_Follow_Ups__c, Leads_Converted__c
            FROM Sales_Activity_KPI__c
            WHERE Sales_Rep__c = :rep.Id
        ];
        Assert.areEqual(rep.Id, kpi.OwnerId, 'the rep owns their row, so the role hierarchy controls who sees it');
        Assert.areEqual(Date.today().toStartOfMonth(), kpi.Period_Start__c);
        Assert.areEqual(1, kpi.Opportunities_Won__c);
        Assert.areEqual(1000, kpi.Won_Amount__c);
        Assert.areEqual(2, kpi.Opportunities_Created__c);
        Assert.areEqual(1, kpi.Tasks_Completed__c);
        Assert.areEqual(1, kpi.Overdue_Follow_Ups__c);
        Assert.areEqual(0, kpi.Leads_Converted__c);

        // Re-running refreshes the same row instead of adding a second one.
        new SalesKpiBatch(Date.today(), null).upsertKpis(new List<User>{ [SELECT Id, Name FROM User WHERE Id = :rep.Id] });
        Assert.areEqual(1, [SELECT COUNT() FROM Sales_Activity_KPI__c WHERE Sales_Rep__c = :rep.Id]);
    }

    @IsTest
    static void usersWithoutActivityGetNoRow() {
        User idle = TestDataFactory.insertUser('kpiidle', 'Standard User', null, new List<String>());
        new SalesKpiBatch(Date.today(), null).upsertKpis(new List<User>{ [SELECT Id, Name FROM User WHERE Id = :idle.Id] });
        Assert.areEqual(0, [SELECT COUNT() FROM Sales_Activity_KPI__c WHERE Sales_Rep__c = :idle.Id]);
    }

    @IsTest
    static void canBeScheduled() {
        Test.startTest();
        Id jobId = System.schedule('Sales KPI test', '0 0 2 * * ?', new SalesKpiBatch());
        Test.stopTest();
        Assert.areEqual('0 0 2 * * ?', [SELECT CronExpression FROM CronTrigger WHERE Id = :jobId].CronExpression);
    }
}
