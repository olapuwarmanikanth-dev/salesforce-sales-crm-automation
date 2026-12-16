// Loads fictional demo data into a scratch org or Developer Edition org.
// All names use the reserved ".example" / "example.com" style and dates are relative to today.
// Safe to re-run: it stops if the demo accounts already exist.
if ([SELECT COUNT() FROM Account WHERE Name LIKE 'Demo - %'] > 0) {
    System.debug('Sample data already loaded; nothing to do.');
    return;
}

List<Account> accounts = new List<Account>{
    new Account(Name = 'Demo - Northwind Fictional', Industry = 'Technology'),
    new Account(Name = 'Demo - Blue Harbor Fictional', Industry = 'Retail'),
    new Account(Name = 'Demo - Granite Peak Fictional', Industry = 'Manufacturing')
};
insert accounts;

List<Lead> leads = new List<Lead>{
    new Lead(FirstName = 'Avery', LastName = 'Demo', Company = 'Demo - Lumen Labs Fictional', Email = 'avery@lumen.example.com',
        LeadSource = 'Web', Industry = 'Technology'),
    new Lead(FirstName = 'Jordan', LastName = 'Demo', Company = 'Demo - Cedar Retail Fictional', Email = 'jordan@cedar.example.com',
        LeadSource = 'Web', Industry = 'Retail'),
    new Lead(FirstName = 'Riley', LastName = 'Demo', Company = 'Demo - Orbit Freight Fictional', Email = 'riley@orbit.example.com',
        LeadSource = 'Trade Show', Industry = 'Transportation', Qualification_Status__c = 'Working'),
    new Lead(FirstName = 'Casey', LastName = 'Demo', Company = 'Demo - Maple Health Fictional', Email = 'casey@maple.example.com',
        LeadSource = 'Phone Inquiry', Industry = 'Healthcare', Qualification_Status__c = 'Qualified',
        Budget_Range__c = '10k-50k', Need__c = 'Replace spreadsheet-based pipeline tracking.'),
    new Lead(FirstName = 'Morgan', LastName = 'Demo', Company = 'Demo - Quartz Media Fictional', Email = 'morgan@quartz.example.com',
        LeadSource = 'Other', Industry = 'Media', Qualification_Status__c = 'Qualified',
        Budget_Range__c = '50k-250k', Need__c = 'Onboarding checklist for new enterprise customers.')
};
insert leads;

Date today = Date.today();
List<Opportunity> opportunities = new List<Opportunity>{
    new Opportunity(Name = 'Demo - Northwind rollout', AccountId = accounts[0].Id, StageName = 'Prospecting',
        CloseDate = today.addDays(45), Amount = 18000),
    new Opportunity(Name = 'Demo - Blue Harbor analytics', AccountId = accounts[1].Id, StageName = 'Needs Analysis',
        CloseDate = today.addDays(30), Amount = 42000, NextStep = 'Discovery workshop', Next_Step_Due__c = today.addDays(3)),
    new Opportunity(Name = 'Demo - Granite Peak support', AccountId = accounts[2].Id, StageName = 'Negotiation/Review',
        CloseDate = today.addDays(10), Amount = 25000, NextStep = 'Send revised quote', Next_Step_Due__c = today.addDays(1)),
    new Opportunity(Name = 'Demo - Northwind pilot', AccountId = accounts[0].Id, StageName = 'Closed Won',
        CloseDate = today.addDays(-5), Amount = 12000),
    new Opportunity(Name = 'Demo - Blue Harbor POS', AccountId = accounts[1].Id, StageName = 'Closed Lost',
        CloseDate = today.addDays(-12), Amount = 9000, Loss_Reason__c = 'Price')
};
insert opportunities;

System.debug('Inserted ' + accounts.size() + ' accounts, ' + leads.size() + ' leads, ' + opportunities.size() + ' opportunities.');
