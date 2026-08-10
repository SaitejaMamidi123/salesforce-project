@IsTest
private class CaseClosureDocumentQueueableTest {
    private class ItapMock implements HttpCalloutMock {
        static Integer callCount = 0;
        static String lastBody;

        public HttpResponse respond(HttpRequest request) {
            callCount++;
            lastBody = request.getBody();

            HttpResponse response = new HttpResponse();
            response.setStatusCode(201);
            response.setBody('{"status":"accepted"}');
            return response;
        }
    }

    @IsTest
    private static void closesCaseGeneratesDocumentAndCallsItap() {
        Case testCase = new Case(
            Subject = 'Queueable closure test',
            Status = 'New',
            Origin = 'Phone'
        );
        insert testCase;

        Test.setMock(HttpCalloutMock.class, new ItapMock());

        Test.startTest();
        testCase.Status = 'Closed';
        update testCase;
        Test.stopTest();

        List<ContentDocumentLink> links = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :testCase.Id
        ];

        System.assert(!links.isEmpty(), 'Expected generated document to be linked to the case.');
        System.assertEquals(1, ItapMock.callCount, 'Expected one outbound ITAP callout for one closed case.');
        System.assert(
            ItapMock.lastBody != null && ItapMock.lastBody.contains('"documents"'),
            'Expected the ITAP payload to include document data.'
        );
    }

    @IsTest
    private static void closedOnInsertAlsoGeneratesDocument() {
        Test.setMock(HttpCalloutMock.class, new ItapMock());

        Test.startTest();
        Case closedCase = new Case(
            Subject = 'Closed on insert',
            Status = 'Closed',
            Origin = 'Web'
        );
        insert closedCase;
        Test.stopTest();

        List<ContentDocumentLink> links = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :closedCase.Id
        ];

        System.assert(!links.isEmpty(), 'Expected generated document to be linked when case is inserted closed.');
        System.assertEquals(1, ItapMock.callCount, 'Expected one outbound ITAP callout for one closed case.');
    }
}
