/** Integration tests for the record-triggered flows (they must be deployed active). */
@IsTest
private class LeadFollowUpFlowTest {
    @IsTest
    static void userOwnedLeadsGetAnInitialContactTask() {
        Lead lead = TestDataFactory.lead('Follow-up Fictional', 'Other', 'Technology');
        insert lead;
        Task task = [SELECT Subject, OwnerId, ActivityDate FROM Task WHERE WhoId = :lead.Id];
        Assert.areEqual('Initial contact: Follow-up Fictional', task.Subject);
        Assert.areEqual(UserInfo.getUserId(), task.OwnerId);
        Assert.areEqual(Date.today().addDays(2), task.ActivityDate);
    }

    @IsTest
    static void queuedLeadsGetTheTaskWhenAUserTakesThemOver() {
        Lead lead = TestDataFactory.lead('Queued Follow-up Fictional', 'Web', 'Technology');
        insert lead;
        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE WhoId = :lead.Id], 'queues cannot own tasks');
        lead.OwnerId = UserInfo.getUserId();
        update lead;
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhoId = :lead.Id]);
    }

    @IsTest
    static void stageChangesCreateTheConfiguredFollowUp() {
        Stage_Follow_Up_Rule__mdt rule = [
            SELECT Stage__c, Task_Subject__c, Follow_Up_Days__c
            FROM Stage_Follow_Up_Rule__mdt
            WHERE DeveloperName = 'Needs_Analysis'
        ];
        Opportunity deal = TestDataFactory.openOpportunity('Fictional stage deal');
        insert deal;
        deal.StageName = rule.Stage__c;
        deal.NextStep = 'Discovery';
        deal.Next_Step_Due__c = Date.today().addDays(5);
        update deal;
        Task task = [SELECT Subject, ActivityDate FROM Task WHERE WhatId = :deal.Id];
        Assert.areEqual(rule.Task_Subject__c, task.Subject);
        Assert.areEqual(Date.today().addDays(rule.Follow_Up_Days__c.intValue()), task.ActivityDate);
    }
}
