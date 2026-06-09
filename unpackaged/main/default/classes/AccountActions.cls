public with sharing class AccountActions {
    public static boolean isFirstRun = TRUE;
    public static void updateContact(List<Account> newAccountList, List<Account> oldAccountList, Map<ID, Account> newAccountsMap , Map<ID, Account> oldAccountsMap) {
        List<Account> accountSAPIdToUpdateList = new List<Account>();
        Map<Id,String> accountChildMapIdDunsToQuery = new Map<Id,String>();
        Map<Id,String> accountParentMapIdDunsToQuery = new Map<Id,String>();
        for (Account newAccount : newAccountList) {
            if(newAccount.Tech_SAP_Id__c != (oldAccountsMap.get(newAccount.Id)).Tech_SAP_Id__c) {
                if(newAccount.RecordTypeId == Label.ACC_RecordTypeId_CompteClient) {
                    accountChildMapIdDunsToQuery.put(newAccount.Id, newAccount.DB_DUNS_Number__c);
                    System.debug('Compte Client : ' + accountChildMapIdDunsToQuery);
                } else if(newAccount.RecordTypeId == Label.ACC_RecordTypeId_CompteSite) {
                    accountParentMapIdDunsToQuery.put(newAccount.ParentId, newAccount.DUNS_SITE__c);
                    System.debug('Compte Site : ' + accountParentMapIdDunsToQuery);
                }
            }
        }
        if(!accountChildMapIdDunsToQuery.isEmpty()) {
            Map<Id, Account> AccountsChildToUpdateMap = new Map<Id, Account>();
            for (Account acc : [SELECT Id, Tech_SAP_Id__c, ParentId, DUNS_SITE__c FROM Account WHERE ParentId IN :accountChildMapIdDunsToQuery.keySet() AND Tech_SAP_Id__c = null]) {
                if(acc.DUNS_SITE__c == accountChildMapIdDunsToQuery.get(acc.ParentId)){
                    acc.Tech_SAP_Id__c = (newAccountsMap.get(acc.ParentId)).Tech_SAP_Id__c;
                    accountSAPIdToUpdateList.add(acc);
                }
            }
        }

        if(!accountParentMapIdDunsToQuery.isEmpty()) {
            Map<Id, Account> AccountsParentToUpdateMap = new Map<Id, Account>();
            for (Account acc : [SELECT Id, Tech_SAP_Id__c, DB_DUNS_Number__c FROM Account WHERE Id IN :accountParentMapIdDunsToQuery.keySet() AND Tech_SAP_Id__c = null]) {
                AccountsParentToUpdateMap.put(acc.Id, acc);
            }

            for (Account newAccount : newAccountList) {
                Account acc = AccountsParentToUpdateMap.get(newAccount.ParentId);
                if(acc != null && newAccount.DUNS_SITE__c == acc.DB_DUNS_Number__c) {
                    acc.Tech_SAP_Id__c = newAccount.Tech_SAP_Id__c;
                    accountSAPIdToUpdateList.add(acc);
                }
            }
        }
        if(accountSAPIdToUpdateList.size() > 0) {
            isFirstRun = FALSE;
            update accountSAPIdToUpdateList;
        }
    }
}