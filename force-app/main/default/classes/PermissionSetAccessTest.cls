/**
 * Least-privilege checks: users get "Minimum Access - Salesforce" plus one permission set,
 * so every permission asserted here comes from the permission set under test.
 */
@IsTest
private class PermissionSetAccessTest {
    private static final String BASE_PROFILE = 'Minimum Access - Salesforce';

    @IsTest
    static void salesRepCanWorkButNotDeleteOrEditSystemFields() {
        User rep = TestDataFactory.insertUser('psrep', BASE_PROFILE, 'Sales_Rep', new List<String>{ 'Sales_Rep' });
        System.runAs(rep) {
            Assert.isTrue(Schema.SObjectType.Lead.isCreateable());
            Assert.isTrue(Schema.SObjectType.Opportunity.isUpdateable());
            Assert.isFalse(Schema.SObjectType.Lead.isDeletable(), 'reps cannot delete leads');
            Assert.isFalse(Schema.SObjectType.Opportunity.isDeletable(), 'reps cannot delete opportunities');
            Assert.isFalse(Schema.SObjectType.Sales_Activity_KPI__c.isCreateable(), 'KPIs are produced by the batch');
            Assert.isTrue(Schema.SObjectType.Sales_Activity_KPI__c.isAccessible());
            Assert.isTrue(Schema.SObjectType.Lead.fields.Routing_Rule__c.isAccessible());
            Assert.isFalse(Schema.SObjectType.Lead.fields.Routing_Rule__c.isUpdateable(), 'routing is automation-owned');
            Assert.isTrue(Schema.SObjectType.Lead.fields.Qualification_Status__c.isUpdateable());
        }
    }

    @IsTest
    static void salesManagerCanDeleteButNotCreateKpis() {
        User manager = TestDataFactory.insertUser('psmgr', BASE_PROFILE, 'Sales_Manager', new List<String>{ 'Sales_Manager' });
        System.runAs(manager) {
            Assert.isTrue(Schema.SObjectType.Lead.isDeletable());
            Assert.isTrue(Schema.SObjectType.Onboarding_Checklist__c.isCreateable());
            Assert.isFalse(Schema.SObjectType.Sales_Activity_KPI__c.isCreateable());
            Assert.isFalse(Schema.SObjectType.Lead.fields.Routing_Rule__c.isUpdateable());
        }
    }

    @IsTest
    static void crmAdminMaintainsConfigurationFields() {
        User admin = TestDataFactory.insertUser('psadm', BASE_PROFILE, null, new List<String>{ 'CRM_Admin' });
        System.runAs(admin) {
            Assert.isTrue(Schema.SObjectType.Sales_Activity_KPI__c.isCreateable());
            Assert.isTrue(Schema.SObjectType.Lead.fields.Routing_Rule__c.isUpdateable());
            Assert.isTrue(Schema.SObjectType.Product2.isCreateable());
        }
    }

    @IsTest
    static void noPermissionSetMeansNoCrmAccess() {
        User nobody = TestDataFactory.insertUser('psnone', BASE_PROFILE, null, new List<String>());
        System.runAs(nobody) {
            Assert.isFalse(Schema.SObjectType.Lead.isAccessible());
            Assert.isFalse(Schema.SObjectType.Onboarding_Checklist__c.isAccessible());
        }
    }

    @IsTest
    static void recordAccessFollowsOwnershipAndTheRoleHierarchy() {
        User repA = TestDataFactory.insertUser('psrepa', BASE_PROFILE, 'Sales_Rep', new List<String>{ 'Sales_Rep' });
        User repB = TestDataFactory.insertUser('psrepb', BASE_PROFILE, 'Sales_Rep', new List<String>{ 'Sales_Rep' });
        User manager = TestDataFactory.insertUser('psmgr2', BASE_PROFILE, 'Sales_Manager', new List<String>{ 'Sales_Manager' });
        Lead lead = TestDataFactory.lead('Private Fictional', 'Other', 'Technology');
        lead.OwnerId = repA.Id;
        insert lead;

        String leadAccess = [SELECT DefaultLeadAccess FROM Organization].DefaultLeadAccess;
        Integer seenByB;
        Integer seenByManager;
        System.runAs(repB) {
            seenByB = [SELECT COUNT() FROM Lead WHERE Id = :lead.Id WITH USER_MODE];
        }
        System.runAs(manager) {
            seenByManager = [SELECT COUNT() FROM Lead WHERE Id = :lead.Id WITH USER_MODE];
        }
        Assert.areEqual(1, seenByManager, 'managers see their reps\' leads through the role hierarchy');
        if (leadAccess == 'None') {
            Assert.areEqual(0, seenByB, 'with private Lead sharing, a peer rep cannot see the lead');
        } else {
            // Org-wide default is not private (see docs/setup.md, step "sharing"): peers can see it.
            Assert.areEqual(1, seenByB);
        }
    }
}
