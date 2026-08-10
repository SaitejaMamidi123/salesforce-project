trigger CaseTrigger on Case (after insert, after update) {
    if (Trigger.isAfter) {
        CaseClosureHandler.enqueueForClosedCases(
            Trigger.new,
            Trigger.isInsert ? null : Trigger.oldMap
        );
    }
}
