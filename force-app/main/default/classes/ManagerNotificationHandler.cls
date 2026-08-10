/**
 * ManagerNotificationHandler
 *
 * Sends an in-app Salesforce notification to the manager
 * when a high-value opportunity (>$100K) is created.
 *
 * Uses Messaging.CustomNotification to display a toast-style
 * notification in the manager's Salesforce UI.
 */
public with sharing class ManagerNotificationHandler {

    public class NotificationRequest {
        @InvocableVariable(label='Manager User ID' required=true)
        public Id managerId;

        @InvocableVariable(label='Opportunity ID' required=true)
        public Id opportunityId;

        @InvocableVariable(label='Opportunity Name' required=true)
        public String opportunityName;

        @InvocableVariable(label='Opportunity Amount' required=true)
        public Decimal amount;

        @InvocableVariable(label='Contact Name' required=true)
        public String contactName;
    }

    public class NotificationResult {
        @InvocableVariable(label='Is Success')
        public Boolean isSuccess;

        @InvocableVariable(label='Error Message')
        public String errorMessage;
    }

    @InvocableMethod(
        label='Send Manager Notification'
        description='Sends an in-app notification to the manager for high-value opportunities.'
    )
    public static List<NotificationResult> sendManagerNotification(
        List<NotificationRequest> requests
    ) {
        List<NotificationResult> results = new List<NotificationResult>();

        for (NotificationRequest req : requests) {
            NotificationResult result = new NotificationResult();
            try {
                // Build the notification title and body
                String title = 'High-Value Opportunity Alert';
                String body = String.format(
                    'New opportunity: {0} (${1}) from {2}. Click to view details.',
                    new List<String>{
                        req.opportunityName,
                        formatCurrency(req.amount),
                        req.contactName
                    }
                );

                // Create custom notification
                Messaging.CustomNotification notification = new Messaging.CustomNotification();
                notification.setTitle(title);
                notification.setBody(body);
                notification.setNotificationTypeId(getCustomNotificationType());
                notification.setTargetId(req.opportunityId);

                // Send to the manager
                notification.send(new Set<String>{ req.managerId });

                result.isSuccess = true;
            } catch (Exception e) {
                result.isSuccess    = false;
                result.errorMessage = e.getMessage();
            }
            results.add(result);
        }

        return results;
    }

    // ─────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────

    private static Id getCustomNotificationType() {
        try {
            CustomNotificationType cntType = [
                SELECT Id
                FROM CustomNotificationType
                WHERE DeveloperName = 'High_Value_Opportunity_Alert'
                LIMIT 1
            ];
            return cntType.Id;
        } catch (QueryException e) {
            // If custom notification type doesn't exist, throw error
            throw new CustomException(
                'Custom Notification Type "High_Value_Opportunity_Alert" not found. ' +
                'Create it in Setup → Custom Notifications.'
            );
        }
    }

    private static String formatCurrency(Decimal amount) {
        return '$' + (amount != null ? String.valueOf(amount.setScale(0)) : '0');
    }

    public class CustomException extends Exception {}
}
