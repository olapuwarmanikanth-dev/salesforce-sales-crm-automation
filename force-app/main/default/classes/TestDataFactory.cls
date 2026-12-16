/** Fictional test records only. */
@IsTest
public class TestDataFactory {
    public static Lead lead(String company, String source, String industry) {
        return new Lead(
            FirstName = 'Pat',
            LastName = 'Example',
            Company = company,
            Email = 'pat@' + company.toLowerCase().replaceAll('[^a-z0-9]', '') + '.example',
            LeadSource = source,
            Industry = industry
        );
    }

    public static Lead qualifiedLead(String company) {
        Lead record = lead(company, 'Other', 'Technology');
        record.Qualification_Status__c = 'Qualified';
        record.Budget_Range__c = '10k-50k';
        record.Need__c = 'Replace spreadsheet-based quoting.';
        return record;
    }

    public static Opportunity openOpportunity(String name) {
        return new Opportunity(Name = name, StageName = 'Prospecting', CloseDate = Date.today().addDays(30));
    }

    public static Opportunity wonOpportunity(String name, Decimal amount) {
        return new Opportunity(Name = name, StageName = 'Closed Won', CloseDate = Date.today(), Amount = amount);
    }

    /** Inserts a user (setup DML is isolated with runAs to avoid mixed-DML errors). */
    public static User insertUser(String alias, String profileName, String roleDeveloperName, List<String> permissionSets) {
        Profile profile = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        String unique = alias + String.valueOf(Math.abs(Crypto.getRandomInteger()));
        User user = new User(
            Alias = alias.left(8),
            Email = alias + '@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Test ' + alias,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profile.Id,
            TimeZoneSidKey = 'America/New_York',
            Username = unique + '@crm-test.example.com'
        );
        System.runAs(new User(Id = UserInfo.getUserId())) {
            if (roleDeveloperName != null) {
                user.UserRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = :roleDeveloperName LIMIT 1].Id;
            }
            insert user;
            List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
            for (PermissionSet ps : [SELECT Id FROM PermissionSet WHERE Name IN :permissionSets]) {
                assignments.add(new PermissionSetAssignment(AssigneeId = user.Id, PermissionSetId = ps.Id));
            }
            insert assignments;
        }
        return user;
    }

    public static Id queueId(String developerName) {
        return [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = :developerName LIMIT 1].Id;
    }
}
