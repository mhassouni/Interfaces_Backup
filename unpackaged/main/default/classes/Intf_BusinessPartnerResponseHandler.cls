/**
 * Created by Michael on 20-03-24.
 */

public with sharing class Intf_BusinessPartnerResponseHandler implements Intf_ResponseHandlerInterface {

    private static final String TREATMENT_OK = 'Done';
    private static final String TREATMENT_ERROR = 'Error';

    private static final String RESPONSE_STATUS_SUCCESS = 'S';
    private static final String RESPONSE_STATUS_ERROR = 'E';

    private static final String SYNC_STATUS_SYNC = 'Sync';
    private static final String SYNC_STATUS_ERROR = 'Error';

    private static final String RECORD_TYPE_COMPTE_SITE = 'Compte_Site';

    public void handleResponses(List<Interface_Response__c> newMessages) {

        List<Interface_Response__c> interfaceResponsesToUpdate = new List<Interface_Response__c>();
        Map<Id, Account> accountsToUpdateById = new Map<Id, Account>();
        Map<Id, Contact> contactsToUpdateById = new Map<Id, Contact>();

        /*
         * Key = Id du Compte C
         * Value = SAP Id retourné par SAP/Talend pour le Compte C
         *
         * Cette map permet de mettre à jour les Comptes S exclus de la payload
         * car ils ont le même DUNS que le Compte C.
         */
        Map<Id, String> sapIdByCompteCId = new Map<Id, String>();

        for (Interface_Response__c interfaceResponse : newMessages) {

            Interface_Response__c intRepToUpdate = new Interface_Response__c(
                Id = interfaceResponse.Id
            );

            try {
                String objectAPIName = ((Id)interfaceResponse.CRM_Number__c).getSobjectType().getDescribe().getName();
                System.debug('======= Intf_BusinessPartnerResponseHandler objectAPIName: ' + objectAPIName);
                System.debug('======= Intf_BusinessPartnerResponseHandler interfaceResponse.CRM_Number__c: ' + interfaceResponse.CRM_Number__c);

                switch on interfaceResponse.Status__c {
                    when 'S' {
                        handleSuccessResponse(
                            interfaceResponse,
                            objectAPIName,
                            accountsToUpdateById,
                            contactsToUpdateById,
                            sapIdByCompteCId
                        );
                        intRepToUpdate.Treatment_Status__c = TREATMENT_OK;
                    }
                    when 'E' {
                        handleErrorResponse(
                            interfaceResponse,
                            objectAPIName,
                            accountsToUpdateById,
                            contactsToUpdateById
                        );
                        intRepToUpdate.Treatment_Status__c = TREATMENT_OK;
                    }
                    when else {
                        intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                        intRepToUpdate.Treatment_Message__c = 'Unknown status code';
                    }
                }

            } catch (Exception e) {
                intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                intRepToUpdate.Treatment_Message__c = e.getMessage();
            }

            interfaceResponsesToUpdate.add(intRepToUpdate);
        }

        /*
         * Après traitement des réponses Talend, on complète les Comptes S non envoyés
         * dans la payload car leur DUNS est identique à celui du Compte C.
         */
        addSameDunsCompteSUpdates(
            sapIdByCompteCId,
            accountsToUpdateById
        );

        List<Account> accountsToUpdate = accountsToUpdateById.values();
        List<Contact> contactsToUpdate = contactsToUpdateById.values();

        System.debug('======= Intf_BusinessPartnerResponseHandler accountsToUpdate: ' + accountsToUpdate);
        System.debug('======= Intf_BusinessPartnerResponseHandler contactsToUpdate: ' + contactsToUpdate);

        if (!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
        }

        if (!contactsToUpdate.isEmpty()) {
            update contactsToUpdate;
        }

        if (!interfaceResponsesToUpdate.isEmpty()) {
            update interfaceResponsesToUpdate;
        }
    }

    /**
     * Status__c = 'S'
     * The global success status concerns only the main Account/Compte C.
     * Response_Message__c can still contain partial errors for Contacts or Comptes S.
     */
    private static void handleSuccessResponse(
        Interface_Response__c interfaceResponse,
        String objectAPIName,
        Map<Id, Account> accountsToUpdateById,
        Map<Id, Contact> contactsToUpdateById,
        Map<Id, String> sapIdByCompteCId
    ) {
        if (objectAPIName == 'Account') {
            Id compteCId = (Id) interfaceResponse.CRM_Number__c;

            // Compte C: CRM_Number__c = Salesforce Account Id, ERP_Number__c = SAP Id.
            // On n'écrase pas Tech_SAP_Id__c si Talend ne renvoie pas ERP_Number__c.
            Account compteCUpdate = new Account(
                Id = compteCId,
                Intf_Sync_Status__c = SYNC_STATUS_SYNC,
                Intf_Synchronisation_Message__c = null
            );

            /*
             * On garde le SAP Id du Compte C pour mettre à jour les Comptes S enfants
             * exclus de la payload car même DUNS que le Compte C.
             */
            if (String.isNotBlank(interfaceResponse.ERP_Number__c)) {
                compteCUpdate.Tech_SAP_Id__c = interfaceResponse.ERP_Number__c;
                sapIdByCompteCId.put(compteCId, interfaceResponse.ERP_Number__c);
            }

            accountsToUpdateById.put(compteCId, compteCUpdate);

            // Detailed results: Contacts + Comptes S.
            parseAndAddDetailedResultsToUpdates(
                interfaceResponse.Response_Message__c,
                accountsToUpdateById,
                contactsToUpdateById
            );

        } else {
            // Existing historical behavior kept for non-Account responses.
            contactsToUpdateById.put((Id)interfaceResponse.CRM_Number__c, new Contact(
                Id = interfaceResponse.CRM_Number__c,
                Intf_Sync_Status__c = SYNC_STATUS_SYNC,
                Intf_Synchronisation_Message__c = null,
                SAP_ID__c = interfaceResponse.ERP_Number__c
            ));
        }
    }

    /**
     * Status__c = 'E'
     * For Account responses, the main error message concerns the Compte C.
     * Response_Message__c can still contain detailed Contact and Compte S results after the main error.
     */
    private static void handleErrorResponse(
        Interface_Response__c interfaceResponse,
        String objectAPIName,
        Map<Id, Account> accountsToUpdateById,
        Map<Id, Contact> contactsToUpdateById
    ) {
        if (objectAPIName == 'Account') {
            // Compte C error message = text before the detailed JSON array, when present.
            accountsToUpdateById.put((Id)interfaceResponse.CRM_Number__c, new Account(
                Id = interfaceResponse.CRM_Number__c,
                Intf_Sync_Status__c = SYNC_STATUS_ERROR,
                Intf_Synchronisation_Message__c = extractMainErrorMessage(interfaceResponse.Response_Message__c)
            ));

            // Detailed results: Contacts + Comptes S, even when Compte C is globally in error.
            parseAndAddDetailedResultsToUpdates(
                interfaceResponse.Response_Message__c,
                accountsToUpdateById,
                contactsToUpdateById
            );

        } else {
            // Existing historical behavior kept for non-Account responses.
            contactsToUpdateById.put((Id)interfaceResponse.CRM_Number__c, new Contact(
                Id = interfaceResponse.CRM_Number__c,
                Intf_Sync_Status__c = SYNC_STATUS_ERROR,
                Intf_Synchronisation_Message__c = interfaceResponse.Response_Message__c
            ));
        }
    }

    /**
     * Met à jour les Comptes S enfants du Compte C qui ont été exclus de la payload
     * parce qu'ils ont le même DUNS que le Compte C.
     *
     * Règle :
     * - CompteS.ParentId = CompteC.Id
     * - CompteS.RecordType.DeveloperName = 'Compte_Site'
     * - CompteS.DUNS_SITE__c = CompteC.DB_DUNS_Number__c
     * - CompteS.Tech_SAP_Id__c = CompteC.Tech_SAP_Id__c / ERP_Number__c
     *
     * Si le Compte S est déjà présent dans accountsToUpdateById, on ne l'écrase pas.
     * Cela permet de conserver prioritairement le détail explicite retourné par Talend
     * dans Response_Message__c.
     */
    private static void addSameDunsCompteSUpdates(
        Map<Id, String> sapIdByCompteCId,
        Map<Id, Account> accountsToUpdateById
    ) {
        if (sapIdByCompteCId == null || sapIdByCompteCId.isEmpty()) {
            return;
        }

        Map<Id, Account> compteCById = new Map<Id, Account>([
            SELECT Id,
                   DB_DUNS_Number__c
            FROM Account
            WHERE Id IN :sapIdByCompteCId.keySet()
        ]);

        for (Account compteS : [
            SELECT Id,
                   ParentId,
                   DUNS_SITE__c,
                   Tech_SAP_Id__c
            FROM Account
            WHERE ParentId IN :sapIdByCompteCId.keySet()
            AND RecordType.DeveloperName = :RECORD_TYPE_COMPTE_SITE
            AND DUNS_SITE__c != null
        ]) {
            Account compteC = compteCById.get(compteS.ParentId);

            if (
                compteC == null ||
                String.isBlank(compteC.DB_DUNS_Number__c) ||
                String.isBlank(compteS.DUNS_SITE__c)
            ) {
                continue;
            }

            String dunsCompteC = normalizeDuns(compteC.DB_DUNS_Number__c);
            String dunsCompteS = normalizeDuns(compteS.DUNS_SITE__c);

            if (
                dunsCompteC == dunsCompteS &&
                !accountsToUpdateById.containsKey(compteS.Id)
            ) {
                accountsToUpdateById.put(compteS.Id, new Account(
                    Id = compteS.Id,
                    Tech_SAP_Id__c = sapIdByCompteCId.get(compteS.ParentId),
                    Intf_Sync_Status__c = SYNC_STATUS_SYNC,
                    Intf_Synchronisation_Message__c = null
                ));
            }
        }
    }

    /**
     * Parses Talend detailed results from Response_Message__c.
     *
     * Supported examples:
     * 1) Success case: JSON array directly.
     *    [{"salesforceContactId":"003...","sapContactId":"75824"}]
     *
     * 2) Error case: main Compte C error + line break + JSON array.
     *    ISO code FR is not correct...
     *    [{"salesforceCompteSId":"001...","sapCompteSId":"6000002101"}]
     *
     * Rules:
     * - salesforceContactId + sapContactId => Contact Sync + SAP_ID__c
     * - salesforceContactId + errorMessage => Contact Error + message
     * - salesforceCompteSId + sapCompteSId => Account/Compte S Sync + Tech_SAP_Id__c
     * - salesforceCompteSId + errorMessage => Account/Compte S Error + message
     */
    private static void parseAndAddDetailedResultsToUpdates(
        String responseMessage,
        Map<Id, Account> accountsToUpdateById,
        Map<Id, Contact> contactsToUpdateById
    ) {
        String jsonDetails = extractJsonArray(responseMessage);

        if (String.isBlank(jsonDetails)) {
            System.debug('======= Intf_BusinessPartnerResponseHandler No detailed JSON returned');
            return;
        }

        try {
            List<ResponseDetail> responseDetails = (List<ResponseDetail>) JSON.deserialize(jsonDetails, List<ResponseDetail>.class);
            System.debug('======= Intf_BusinessPartnerResponseHandler responseDetails: ' + responseDetails);

            for (ResponseDetail detail : responseDetails) {
                addContactUpdate(detail, contactsToUpdateById);
                addCompteSUpdate(detail, accountsToUpdateById);
            }

        } catch (Exception e) {
            // Historical behavior was to ignore missing/unreadable contact details.
            // We keep the same approach so the Compte C update is not blocked by a detail parsing issue.
            System.debug('======= Intf_BusinessPartnerResponseHandler Unable to parse detailed response: ' + e.getMessage());
        }
    }

    private static void addContactUpdate(ResponseDetail detail, Map<Id, Contact> contactsToUpdateById) {
        if (detail == null || String.isBlank(detail.salesforceContactId)) {
            return;
        }

        if (!String.isBlank(detail.sapContactId)) {
            contactsToUpdateById.put((Id)detail.salesforceContactId, new Contact(
                Id = detail.salesforceContactId,
                SAP_ID__c = detail.sapContactId,
                Intf_Sync_Status__c = SYNC_STATUS_SYNC,
                Intf_Synchronisation_Message__c = null
            ));

        } else if (!String.isBlank(detail.errorMessage)) {
            contactsToUpdateById.put((Id)detail.salesforceContactId, new Contact(
                Id = detail.salesforceContactId,
                Intf_Sync_Status__c = SYNC_STATUS_ERROR,
                Intf_Synchronisation_Message__c = detail.errorMessage
            ));
        }
    }

    private static void addCompteSUpdate(ResponseDetail detail, Map<Id, Account> accountsToUpdateById) {
        if (detail == null || String.isBlank(detail.salesforceCompteSId)) {
            return;
        }

        if (!String.isBlank(detail.sapCompteSId)) {
            accountsToUpdateById.put((Id)detail.salesforceCompteSId, new Account(
                Id = detail.salesforceCompteSId,
                Tech_SAP_Id__c = detail.sapCompteSId,
                Intf_Sync_Status__c = SYNC_STATUS_SYNC,
                Intf_Synchronisation_Message__c = null
            ));

        } else if (!String.isBlank(detail.errorMessage)) {
            accountsToUpdateById.put((Id)detail.salesforceCompteSId, new Account(
                Id = detail.salesforceCompteSId,
                Intf_Sync_Status__c = SYNC_STATUS_ERROR,
                Intf_Synchronisation_Message__c = detail.errorMessage
            ));
        }
    }

    /**
     * Returns the JSON array contained in Response_Message__c.
     * If Response_Message__c is already a JSON array, returns it as-is.
     * If it contains text before the JSON array, returns only the JSON part.
     */
    private static String extractJsonArray(String responseMessage) {
        if (String.isBlank(responseMessage)) {
            return null;
        }

        Integer startIndex = responseMessage.indexOf('[');
        Integer endIndex = responseMessage.lastIndexOf(']');

        if (startIndex < 0 || endIndex < startIndex) {
            return null;
        }

        return responseMessage.substring(startIndex, endIndex + 1);
    }

    /**
     * Returns the main Compte C error message.
     * If a JSON array exists after the error message, it is removed.
     */
    private static String extractMainErrorMessage(String responseMessage) {
        if (String.isBlank(responseMessage)) {
            return responseMessage;
        }

        Integer jsonStartIndex = responseMessage.indexOf('[');
        if (jsonStartIndex > 0) {
            return responseMessage.substring(0, jsonStartIndex).trim();
        }

        return responseMessage;
    }

    private static String normalizeDuns(String duns) {
        return String.isBlank(duns) ? null : duns.trim();
    }

    public class ResponseDetail {
        public String salesforceContactId { get; set; }
        public String sapContactId { get; set; }
        public String salesforceCompteSId { get; set; }
        public String sapCompteSId { get; set; }
        public String errorMessage { get; set; }
    }
}