public with sharing class CaseClosureHandler {
    @TestVisible private static final String CLOSED_STATUS = 'Closed';

    public static void enqueueForClosedCases(List<Case> newList, Map<Id, Case> oldMap) {
        if (newList == null || newList.isEmpty()) {
            return;
        }

        Set<Id> caseIdsToProcess = new Set<Id>();

        for (Case c : newList) {
            if (c.Status != CLOSED_STATUS) {
                continue;
            }

            if (oldMap == null) {
                caseIdsToProcess.add(c.Id);
                continue;
            }

            Case oldCase = oldMap.get(c.Id);
            if (oldCase == null || oldCase.Status != CLOSED_STATUS) {
                caseIdsToProcess.add(c.Id);
            }
        }

        if (!caseIdsToProcess.isEmpty()) {
            System.enqueueJob(new CaseClosureDocumentQueueable(new List<Id>(caseIdsToProcess)));
        }
    }
}
