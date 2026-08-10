public with sharing class CaseClosureDocumentQueueable implements Queueable, Database.AllowsCallouts {
    @TestVisible private static final String CLOSED_STATUS = 'Closed';
    @TestVisible private static final String ITAP_ENDPOINT = 'https://example.org/itap/documents';

    private final List<Id> caseIds;

    public CaseClosureDocumentQueueable(List<Id> caseIds) {
        this.caseIds = caseIds == null ? new List<Id>() : caseIds.deepClone();
    }

    public void execute(QueueableContext context) {
        if (caseIds.isEmpty()) {
            return;
        }

        List<Case> closedCases = [
            SELECT Id, CaseNumber, Status
            FROM Case
            WHERE Id IN :caseIds
            AND Status = :CLOSED_STATUS
        ];

        if (closedCases.isEmpty()) {
            return;
        }

        List<ContentVersion> versionsToInsert = new List<ContentVersion>();
        List<ItapDocumentPayload> outboundDocuments = new List<ItapDocumentPayload>();

        for (Case c : closedCases) {
            String caseNumber = String.isBlank(c.CaseNumber) ? String.valueOf(c.Id) : c.CaseNumber;
            Blob pdfBlob = generateCasePdf(c.Id, caseNumber);
            String title = 'Case-' + caseNumber + '-Closure';

            versionsToInsert.add(new ContentVersion(
                Title = title,
                PathOnClient = title + '.pdf',
                VersionData = pdfBlob,
                FirstPublishLocationId = c.Id
            ));

            outboundDocuments.add(new ItapDocumentPayload(
                c.Id,
                caseNumber,
                title + '.pdf',
                EncodingUtil.base64Encode(pdfBlob)
            ));
        }

        if (!versionsToInsert.isEmpty()) {
            insert versionsToInsert;
        }

        sendToItap(outboundDocuments);
    }

    private static Blob generateCasePdf(Id caseId, String caseNumber) {
        if (Test.isRunningTest()) {
            return Blob.valueOf('Test PDF for Case ' + caseNumber);
        }

        PageReference pdfPage = Page.CaseClosurePdf;
        pdfPage.getParameters().put('id', (String) caseId);
        return pdfPage.getContentAsPDF();
    }

    @TestVisible
    private static void sendToItap(List<ItapDocumentPayload> documents) {
        if (documents == null || documents.isEmpty()) {
            return;
        }

        HttpRequest request = new HttpRequest();
        request.setEndpoint(ITAP_ENDPOINT);
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');
        request.setTimeout(120000);
        request.setBody(JSON.serialize(new ItapBulkPayload(documents)));

        Http http = new Http();

        try {
            HttpResponse response = http.send(request);
            if (response.getStatusCode() < 200 || response.getStatusCode() >= 300) {
                System.debug(LoggingLevel.ERROR,
                    'ITAP callout failed with status ' + response.getStatusCode() + ': ' + response.getBody());
            }
        } catch (Exception ex) {
            System.debug(LoggingLevel.ERROR, 'ITAP callout exception: ' + ex.getMessage());
        }
    }

    public class ItapDocumentPayload {
        public Id caseId;
        public String caseNumber;
        public String fileName;
        public String base64Content;

        public ItapDocumentPayload(Id caseId, String caseNumber, String fileName, String base64Content) {
            this.caseId = caseId;
            this.caseNumber = caseNumber;
            this.fileName = fileName;
            this.base64Content = base64Content;
        }
    }

    public class ItapBulkPayload {
        public String sourceSystem;
        public List<ItapDocumentPayload> documents;

        public ItapBulkPayload(List<ItapDocumentPayload> documents) {
            this.sourceSystem = 'Salesforce';
            this.documents = documents;
        }
    }
}
