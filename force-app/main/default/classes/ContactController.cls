public with sharing class ContactController {
    @AuraEnabled(cacheable = true)
    public static List<Contact> findContacts(string searchKey){
    string key = '%'+searchKey+'%';
    List<Contact>contactsToBEReturned = [select Id ,Name ,Title
    
    from contact where name like :key Limit 10];
    
    return contactsToBEReturned;
    }
    @AuraEnabled(cacheable = true)
        public static List<Contact> getContacts(Id recordId) {
            return [
                SELECT Id, Name, Email, Phone, Is_Active__c
                FROM Contact
                WHERE AccountId = :recordId
            ];
        }
    }