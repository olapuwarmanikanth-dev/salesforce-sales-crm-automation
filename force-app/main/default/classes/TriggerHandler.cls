/**
 * Minimal trigger framework: each object has exactly one trigger, which delegates to a
 * TriggerHandler subclass. Handlers can be bypassed by name (for example during data loads).
 */
public virtual class TriggerHandler {
    private static final Set<String> BYPASSED = new Set<String>();

    public static void bypass(String handlerName) {
        BYPASSED.add(handlerName);
    }

    public static void clearBypass(String handlerName) {
        BYPASSED.remove(handlerName);
    }

    public static Boolean isBypassed(String handlerName) {
        return BYPASSED.contains(handlerName);
    }

    public void run() {
        if (!Trigger.isExecuting || isBypassed(handlerName())) {
            return;
        }
        switch on Trigger.operationType {
            when BEFORE_INSERT {
                beforeInsert(Trigger.new);
            }
            when BEFORE_UPDATE {
                beforeUpdate(Trigger.new, Trigger.oldMap);
            }
            when AFTER_INSERT {
                afterInsert(Trigger.new);
            }
            when AFTER_UPDATE {
                afterUpdate(Trigger.new, Trigger.oldMap);
            }
            when else {
                return;
            }
        }
    }

    protected virtual String handlerName() {
        return 'TriggerHandler';
    }

    @SuppressWarnings('PMD.EmptyStatementBlock')
    protected virtual void beforeInsert(List<SObject> newRecords) {
    }

    @SuppressWarnings('PMD.EmptyStatementBlock')
    protected virtual void beforeUpdate(List<SObject> newRecords, Map<Id, SObject> oldMap) {
    }

    @SuppressWarnings('PMD.EmptyStatementBlock')
    protected virtual void afterInsert(List<SObject> newRecords) {
    }

    @SuppressWarnings('PMD.EmptyStatementBlock')
    protected virtual void afterUpdate(List<SObject> newRecords, Map<Id, SObject> oldMap) {
    }
}
