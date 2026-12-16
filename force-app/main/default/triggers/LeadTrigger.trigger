/** The only Lead trigger: all logic lives in LeadTriggerHandler. */
trigger LeadTrigger on Lead(before insert, after insert, after update) {
    new LeadTriggerHandler().run();
}
