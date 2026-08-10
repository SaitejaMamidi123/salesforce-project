/**
 * LeadConversionHandler
 *
 * Invocable Apex class called by the "Lead to Opportunity Flow".
 * Converts a Lead into Account, Contact, and Opportunity.
 * On DUPLICATES_DETECTED errors, automatically merges with the
 * existing matching Contact / Account instead of failing.
 */
public with sharing class LeadConversionHandler {

    // ─────────────────────────────────────────────
    // Inner classes used as Flow Action parameters
    // ─────────────────────────────────────────────

    public class ConversionRequest {
        @InvocableVariable(label='Lead ID' required=true)
        public Id leadId;

        @InvocableVariable(label='Opportunity Name')
        public String opportunityName;

        @InvocableVariable(label='Convert With Opportunity' required=true)
        public Boolean convertWithOpportunity;
    }

    public class ConversionResult {
        @InvocableVariable(label='Account ID')
        public Id accountId;

        @InvocableVariable(label='Contact ID')
        public Id contactId;

        @InvocableVariable(label='Opportunity ID')
        public Id opportunityId;

        @InvocableVariable(label='Is Success')
        public Boolean isSuccess;

        @InvocableVariable(label='Error Message')
        public String errorMessage;
    }

    // ─────────────────────────────────────────────
    // Invocable Method
    // ─────────────────────────────────────────────

    @InvocableMethod(
        label='Convert Lead to Opportunity'
        description='Converts a Lead into Account, Contact, and Opportunity. On DUPLICATES_DETECTED, merges with existing matching records.'
    )
    public static List<ConversionResult> convertLead(List<ConversionRequest> requests) {
        List<ConversionResult> results = new List<ConversionResult>();

        for (ConversionRequest req : requests) {
            ConversionResult result = new ConversionResult();
            try {
                Lead lead = [
                    SELECT Id, IsConverted, OwnerId, Email, Company
                    FROM Lead
                    WHERE Id = :req.leadId
                    LIMIT 1
                ];

                if (lead.IsConverted) {
                    result.isSuccess    = false;
                    result.errorMessage = 'Lead is already converted.';
                    results.add(result);
                    continue;
                }

                LeadStatus convertedStatus = [
                    SELECT MasterLabel FROM LeadStatus
                    WHERE IsConverted = true
                    LIMIT 1
                ];

                Database.LeadConvert lc = buildLeadConvert(lead, req, convertedStatus.MasterLabel);
                Database.LeadConvertResult lcr = Database.convertLead(lc, false);

                // On duplicate detection, retry by linking to existing Account / Contact
                if (!lcr.isSuccess() && hasDuplicateError(lcr)) {
                    lc  = resolveAndRetry(lead, req, convertedStatus.MasterLabel);
                    lcr = Database.convertLead(lc, false);
                }

                if (lcr.isSuccess()) {
                    result.accountId     = lcr.getAccountId();
                    result.contactId     = lcr.getContactId();
                    result.opportunityId = lcr.getOpportunityId();
                    result.isSuccess     = true;
                } else {
                    result.isSuccess    = false;
                    result.errorMessage = lcr.getErrors()[0].getMessage();
                }

            } catch (Exception e) {
                result.isSuccess    = false;
                result.errorMessage = e.getMessage();
            }
            results.add(result);
        }
        return results;
    }

    // ─────────────────────────────────────────────
    // Private helpers
    // ─────────────────────────────────────────────

    private static Database.LeadConvert buildLeadConvert(
        Lead lead,
        ConversionRequest req,
        String status
    ) {
        Database.LeadConvert lc = new Database.LeadConvert();
        lc.setLeadId(lead.Id);
        lc.setConvertedStatus(status);
        lc.setDoNotCreateOpportunity(req.convertWithOpportunity != true);

        String oppName = String.isNotBlank(req.opportunityName)
            ? req.opportunityName
            : lead.Company;
        if (String.isNotBlank(oppName)) {
            lc.setOpportunityName(oppName);
        }
        return lc;
    }

    private static Boolean hasDuplicateError(Database.LeadConvertResult lcr) {
        for (Database.Error err : lcr.getErrors()) {
            if (err.getStatusCode() == StatusCode.DUPLICATES_DETECTED) {
                return true;
            }
        }
        return false;
    }

    private static Database.LeadConvert resolveAndRetry(
        Lead lead,
        ConversionRequest req,
        String status
    ) {
        Database.LeadConvert lc = buildLeadConvert(lead, req, status);

        if (String.isNotBlank(lead.Email)) {
            List<Contact> existing = [
                SELECT Id FROM Contact
                WHERE Email = :lead.Email
                LIMIT 1
            ];
            if (!existing.isEmpty()) {
                lc.setContactId(existing[0].Id);
            }
        }

        if (String.isNotBlank(lead.Company)) {
            List<Account> existing = [
                SELECT Id FROM Account
                WHERE Name = :lead.Company
                LIMIT 1
            ];
            if (!existing.isEmpty()) {
                lc.setAccountId(existing[0].Id);
            }
        }

        return lc;
    }
}
