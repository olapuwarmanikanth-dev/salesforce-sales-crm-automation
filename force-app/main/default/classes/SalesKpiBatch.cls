/**
 * Rebuilds one month's Sales_Activity_KPI__c row per active user (default: the current month).
 * Idempotent: rows are upserted on Unique_Key__c, so re-running only refreshes the numbers.
 *
 * Runs without sharing on purpose: it is an admin-scheduled job that must count every rep's
 * records. Each row is owned by its rep, so normal sharing (role hierarchy) applies to readers.
 * Schedule it with: System.schedule('Sales KPI nightly', '0 0 2 * * ?', new SalesKpiBatch());
 */
public without sharing class SalesKpiBatch implements Database.Batchable<SObject>, Schedulable {
    private final Date periodStart;
    private final Date periodEnd;
    private final Set<Id> onlyUserIds;

    public SalesKpiBatch() {
        this(Date.today(), null);
    }

    public SalesKpiBatch(Date anyDayInMonth, Set<Id> onlyUserIds) {
        this.periodStart = anyDayInMonth.toStartOfMonth();
        this.periodEnd = this.periodStart.addMonths(1);
        this.onlyUserIds = onlyUserIds;
    }

    public Database.QueryLocator start(Database.BatchableContext context) {
        if (onlyUserIds != null) {
            Set<Id> ids = onlyUserIds;
            return Database.getQueryLocator(
                [SELECT Id, Name FROM User WHERE IsActive = TRUE AND UserType = 'Standard' AND Id IN :ids]
            );
        }
        return Database.getQueryLocator([SELECT Id, Name FROM User WHERE IsActive = TRUE AND UserType = 'Standard']);
    }

    public void execute(Database.BatchableContext context, List<User> scope) {
        upsertKpis(scope);
    }

    @SuppressWarnings('PMD.EmptyStatementBlock')
    public void finish(Database.BatchableContext context) {
    }

    public void execute(SchedulableContext context) {
        Database.executeBatch(new SalesKpiBatch(), 200);
    }

    @TestVisible
    private void upsertKpis(List<User> users) {
        Set<Id> ids = new Map<Id, User>(users).keySet();
        Datetime startAt = Datetime.newInstance(periodStart, Time.newInstance(0, 0, 0, 0));
        Datetime endAt = Datetime.newInstance(periodEnd, Time.newInstance(0, 0, 0, 0));
        Date startDay = periodStart;
        Date endDay = periodEnd;

        Map<Id, Integer> tasksDone = counts(
            [
                SELECT OwnerId, COUNT(Id) n
                FROM Task
                WHERE OwnerId IN :ids AND IsClosed = TRUE AND CompletedDateTime >= :startAt AND CompletedDateTime < :endAt
                GROUP BY OwnerId
            ]
        );
        Map<Id, Integer> overdue = counts(
            [
                SELECT OwnerId, COUNT(Id) n
                FROM Task
                WHERE OwnerId IN :ids AND IsClosed = FALSE AND ActivityDate < TODAY
                GROUP BY OwnerId
            ]
        );
        Map<Id, Integer> created = counts(
            [
                SELECT OwnerId, COUNT(Id) n
                FROM Opportunity
                WHERE OwnerId IN :ids AND CreatedDate >= :startAt AND CreatedDate < :endAt
                GROUP BY OwnerId
            ]
        );
        Map<Id, Integer> converted = counts(
            [
                SELECT OwnerId, COUNT(Id) n
                FROM Lead
                WHERE OwnerId IN :ids AND IsConverted = TRUE AND ConvertedDate >= :startDay AND ConvertedDate < :endDay
                GROUP BY OwnerId
            ]
        );
        Map<Id, Integer> won = new Map<Id, Integer>();
        Map<Id, Decimal> wonAmount = new Map<Id, Decimal>();
        for (AggregateResult row : [
            SELECT OwnerId, COUNT(Id) n, SUM(Amount) amount
            FROM Opportunity
            WHERE OwnerId IN :ids AND IsWon = TRUE AND CloseDate >= :startDay AND CloseDate < :endDay
            GROUP BY OwnerId
        ]) {
            won.put((Id) row.get('OwnerId'), (Integer) row.get('n'));
            wonAmount.put((Id) row.get('OwnerId'), (Decimal) row.get('amount'));
        }

        String period = Datetime.newInstance(periodStart, Time.newInstance(12, 0, 0, 0)).format('yyyy-MM');
        Set<String> keys = new Set<String>();
        for (User rep : users) {
            keys.add(rep.Id + '-' + period);
        }
        Set<String> existingKeys = new Set<String>();
        for (Sales_Activity_KPI__c existing : [
            SELECT Unique_Key__c
            FROM Sales_Activity_KPI__c
            WHERE Unique_Key__c IN :keys
        ]) {
            existingKeys.add(existing.Unique_Key__c);
        }

        List<Sales_Activity_KPI__c> rows = new List<Sales_Activity_KPI__c>();
        for (User rep : users) {
            String key = rep.Id + '-' + period;
            Sales_Activity_KPI__c row = new Sales_Activity_KPI__c(
                Name = (rep.Name + ' ' + period).left(80),
                OwnerId = rep.Id,
                Sales_Rep__c = rep.Id,
                Period_Start__c = periodStart,
                Unique_Key__c = key,
                Tasks_Completed__c = valueOf(tasksDone, rep.Id),
                Overdue_Follow_Ups__c = valueOf(overdue, rep.Id),
                Opportunities_Created__c = valueOf(created, rep.Id),
                Opportunities_Won__c = valueOf(won, rep.Id),
                Leads_Converted__c = valueOf(converted, rep.Id),
                Won_Amount__c = wonAmount.containsKey(rep.Id) && wonAmount.get(rep.Id) != null ? wonAmount.get(rep.Id) : 0
            );
            Boolean anyActivity =
                row.Tasks_Completed__c + row.Overdue_Follow_Ups__c + row.Opportunities_Created__c +
                row.Opportunities_Won__c + row.Leads_Converted__c > 0;
            // Users with no activity get no row, unless one exists and must be reset to zero.
            if (anyActivity || existingKeys.contains(key)) {
                rows.add(row);
            }
        }
        if (!rows.isEmpty()) {
            for (Database.UpsertResult result : Database.upsert(rows, Sales_Activity_KPI__c.Unique_Key__c, false)) {
                if (!result.isSuccess()) {
                    System.debug(LoggingLevel.WARN, 'KPI upsert failed: ' + result.getErrors()[0].getMessage());
                }
            }
        }
    }

    private static Map<Id, Integer> counts(List<AggregateResult> rows) {
        Map<Id, Integer> byOwner = new Map<Id, Integer>();
        for (AggregateResult row : rows) {
            byOwner.put((Id) row.get('OwnerId'), (Integer) row.get('n'));
        }
        return byOwner;
    }

    private static Integer valueOf(Map<Id, Integer> values, Id userId) {
        return values.containsKey(userId) ? values.get(userId) : 0;
    }
}
