public with sharing class Intf_AccountTriggerHandler {
    private static final String DEFAULT_TRIGGERING_SYNC_STATUS = System.Label.Intf_Default_Oppy_BP_Status_Sync != null ? System.Label.Intf_Default_Oppy_BP_Status_Sync : '4 - Accord de principe';
    private static final String INTERFACE_NAME = 'Account_SAP';
    private static final Set<Id> accId = new Set<Id>();
    private static final Map<Id, Account> newAccounts = new Map<Id, Account>();

    public without sharing class sendLikendBPsToSAP implements Intf_Framework_Triggers.Handler {
        public void handle() {

            List<Intf_Activation__mdt> interfaceActivations = new List<Intf_Activation__mdt>([SELECT Id, Active__c FROM Intf_Activation__mdt WHERE Interface_Name__c = :INTERFACE_NAME]);

            if (!Test.isRunningTest() && (interfaceActivations.isEmpty() || interfaceActivations[0].Active__c == false)) { return; }

            Map<Id, Account> oldAccounts = (Map<Id, Account>)Trigger.oldMap;
            Map<Id, Account> newAccounts = (Map<Id, Account>)Trigger.newMap;
            Map<Id, Account> accsToSend = new Map<Id, Account>();
            // List<Opportunity> b2cOppies = new List<Opportunity>();
            // Map<Id, Opportunity> b2bOppies = new Map<Id, Opportunity>();
            // List<Opportunity> oppsToUpdate = new List<Opportunity>();
            // List<InvolvedStakeholder__c> involvedStakeholders = new List<InvolvedStakeholder__c>();
            // Set<Id> oppId = new Set<Id>();
            // Map<Id, Id> oppIdByinvolvedStakeholderIds = new Map<Id, Id>();
            // Map<Id, Opportunity> oppByAccountIds = new Map<Id, Opportunity>();

            System.debug('========================== Intf_AccountTriggerHandler sendB2CLinkedBPs Intf_RecursiveValidator.isAlreadyDone(): ' + Intf_RecursiveValidator.isAlreadyDone());

            if (!Intf_RecursiveValidator.isAlreadyDone()) {
                for(Account account : newAccounts.values()){
                    Account oldAcc = oldAccounts.get(account.Id);
                    if((oldAcc.Tech_SAP_Id__c != null && oldAcc.Tech_SAP_Id__c != '') && (oldAcc.Ligne1__c != account.Ligne1__c||
                        oldAcc.Name != account.Name ||
                        oldAcc.Name_2__c != account.Name_2__c ||
                        oldAcc.Name_3__c != account.Name_3__c ||
                        oldAcc.Code_de_gestion__c != account.Code_de_gestion__c ||
                        oldAcc.Ligne2__c != account.Ligne2__c ||
                        oldAcc.Ligne3__c != account.Ligne3__c ||
                        oldAcc.Ville__c != account.Ville__c ||
                        oldAcc.CodePostal__c != account.CodePostal__c ||
                        //oldAcc.Province__c != account.Province__c ||
                        //oldAcc.Pays__c != account.Pays__c ||
                        //oldAcc.CodePays__c != account.CodePays__c ||
                        oldAcc.Boite_postale__c != account.Boite_postale__c ||
                        //oldAcc.DB_Valeur_ID_Prefere__c != account.DB_Valeur_ID_Prefere__c ||
                        //oldAcc.DB_Autre_Identifiant_National__c != account.DB_Autre_Identifiant_National__c ||
                        //oldAcc.DB_Valeur_Taxe__c != account.DB_Valeur_Taxe__c ||
                        //oldAcc.DB_ID_Prefere__c != account.DB_ID_Prefere__c ||
                        oldAcc.DB_Forme_Juridique_Generale__c != account.DB_Forme_Juridique_Generale__c ||
                        oldAcc.TECH_SAP_Language__c != account.TECH_SAP_Language__c||
                        oldAcc.classification_fiscale_client__c != account.classification_fiscale_client__c ||
                        oldAcc.Ligne1Exploitation__c != account.Ligne1Exploitation__c ||
                        oldAcc.Ligne2Exploitation__c != account.Ligne2Exploitation__c ||
                        oldAcc.Ligne3Exploitation__c != account.Ligne3Exploitation__c ||
                        oldAcc.Ligne4Exploitation__c != account.Ligne4Exploitation__c ||
                        oldAcc.VilleExploitation__c != account.VilleExploitation__c ||
                        oldAcc.CodePostalExploitation__c != account.CodePostalExploitation__c ||
                        oldAcc.PaysExploitation__c != account.PaysExploitation__c ||
                        oldAcc.ProvinceExploitation__c != account.ProvinceExploitation__c)
                    ){
                        System.debug('account.RecordType.DeveloperName :' + account.RecordType.DeveloperName);
                        System.debug('account.RecordId :' + account.RecordTypeId);
                        accsToSend.put(account.Id, account);
                    }
                }
                if(!accsToSend.isEmpty()){
                    // involvedStakeholders = [SELECT Id, InvolvedAccount__c, Role__c, Opportunity__c, Opportunity__r.SalesAreaData__c, InvolvedAccount__r.OK_Interface__c, Opportunity__r.StageName FROM InvolvedStakeholder__c WHERE InvolvedAccount__c IN :accId];
                    // for(InvolvedStakeholder__c involvedStakeholder : involvedStakeholders) {
                    //     if(involvedStakeholder.Opportunity__c != null && (involvedStakeholder.Opportunity__r.StageName == DEFAULT_TRIGGERING_SYNC_STATUS || involvedStakeholder.Opportunity__r.StageName == '5 - Contrat signé')) {
                    //         oppIdByinvolvedStakeholderIds.put(involvedStakeholder.InvolvedAccount__c, involvedStakeholder.Opportunity__c); 
                    //         //oppId.add(involvedStakeholder.Opportunity__c);
                    //     }
                    // }
                    // oppsToUpdate = [SELECT Id, StageName, Contact_B2C__c, CurrencyIsoCode, TypeContrat__c, SalesAreaData__c, AccountId FROM Opportunity WHERE AccountId IN :accId];
                    // oppsToUpdate = [SELECT Id, StageName, Contact_B2C__c, CurrencyIsoCode, TypeContrat__c, SalesAreaData__c, AccountId FROM Opportunity WHERE Id IN :oppIdByinvolvedStakeholderIds.values()];
                    // for (Opportunity opportunity : oppsToUpdate) {
                    //     if (opportunity.StageName == DEFAULT_TRIGGERING_SYNC_STATUS || opportunity.StageName == '5 - Contrat signé') {
                    //         //Need to see if B2C or B2B Opportunity

                    //         // if (opportunity.Contact_B2C__c != null) {
                    //         //     //B2C
                    //         //         b2cOppies.add(opportunity);
                    //         // } else {
                    //         //     //B2B
                    //         //     b2bOppies.put(opportunity.Id, opportunity);
                    //         // }
                    //         if(!oppByAccountIds.containsKey(opportunity.AccountId)){
                    //             oppByAccountIds.put(opportunity.AccountId, opportunity);
                    //         }
                    //         // if(opportunity.Contact_B2C__c != null && oldContacts.keySet().contains(opportunity.Contact_B2C__c)){
                    //         //     oppByAccountIds.put(opportunity.AccountId, opportunity);
                    //         // }
                    //     }
                    // }
                    // if(!oppByAccountIds.isEmpty()){
                    //     for(Opportunity opportunity : oppByAccountIds.values()) {
                    //         if(opportunity.Contact_B2C__c != null) {
                    //             //B2C
                    //             b2cOppies.add(opportunity);
                    //         } else {
                    //             //B2B
                    //             b2bOppies.put(opportunity.Id, opportunity);
                    //         }
                    //     }
                    // }

                    // System.debug('========================== Intf_AccountTriggerHandler handle b2bOppies: ' + b2bOppies);
                    // System.debug('========================== Intf_AccountTriggerHandler handle b2cOppies: ' + b2cOppies);

                    // if (!b2bOppies.isEmpty()) {
                    //     sendB2BLinkedBPs(b2bOppies);
                    // }
                    // if (!b2cOppies.isEmpty()) {
                    //     sendB2CLinkedBPs(b2cOppies);
                    // }
                    sendB2BLinkedBPs(accsToSend);
                }
                
                Intf_RecursiveValidator.setAlreadyDone();
            }
        }
    }

    private static void sendB2BLinkedBPs(Map<Id, Account> accsToSend) {

        Set<Id> accountsToSend = new Set<Id>();
        Set<Id> sadIds = new Set<Id>();
        Set<Id> saIds = new Set<Id>();
        Map<Id, InvolvedStakeholder__c> steakHolderByByAccountIds = new Map<Id, InvolvedStakeholder__c>();
        Map<Id, SalesAreaData__c> sadByIds = new Map<Id, SalesAreaData__c>();
        Map<Id, Id> sadIdsByOppyIds = new Map<Id, Id>();
        Map<Id, Id> oppyIdsByAccountIds = new Map<Id, Id>();
        Map<Id, Account> accountByIds = new Map<Id, Account>();
        Map<Id, Framework_Agreement__c> agreementsBySaIds = new Map<Id, Framework_Agreement__c>();
        Map<Id, Map<Id, Contact>> contactsByAccountIds = new Map<Id, Map<Id, Contact>>();
        Map<Id, List<String>> rolesByContactIds = new Map<Id, List<String>>();
        Set<Id> contactIds = new Set<Id>();

        // for (InvolvedStakeholder__c involvedStakeholder : [SELECT Id, InvolvedAccount__c, Role__c, Opportunity__c, Opportunity__r.SalesAreaData__c, InvolvedAccount__r.OK_Interface__c FROM InvolvedStakeholder__c WHERE Opportunity__c in :oppiesToSend.keySet() AND InvolvedAccount__c IN :accId]) {

        //     if (!involvedStakeholder.InvolvedAccount__r.OK_Interface__c) {
        //         accountsToSend.add(involvedStakeholder.InvolvedAccount__c);
        //         oppyIdsByAccountIds.put(involvedStakeholder.InvolvedAccount__c, involvedStakeholder.Opportunity__c);
        //         sadIds.add(involvedStakeholder.Opportunity__r.SalesAreaData__c);
        //         sadIdsByOppyIds.put(involvedStakeholder.Opportunity__c, involvedStakeholder.Opportunity__r.SalesAreaData__c);
        //         steakHolderByByAccountIds.put(involvedStakeholder.InvolvedAccount__c, involvedStakeholder);
        //     }
        // }

        for (AccountContactRelation acr : [
                SELECT Id, Contact.Fonction__c, Contact.ServiceDepartement__c, Contact.MobilePhone, Contact.Telephone_fixe__c, Contact.Fax, Contact.Email, Contact.Salutation, Contact.FirstName, Contact.LastName, AccountId, Contact.TECH_SAP_Language__c, Contact.SAP_ID__c, ContactId
                FROM AccountContactRelation
                WHERE AccountId in :accsToSend.keySet()
        ]) {

            if (!contactsByAccountIds.containsKey(acr.AccountId)) {
                contactsByAccountIds.put(acr.AccountId, new Map<Id, Contact>());
            }

            contactsByAccountIds.get(acr.AccountId).put(acr.ContactId, acr.Contact);
            contactIds.add(acr.ContactId);
        }

        System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs contactsByAccountIds: ' + contactsByAccountIds);


//        for (RoleContact__c roleContact : [SELECT Id, Contact__c  FROM RoleContact__c WHERE Opportunite__c in :oppiesToSend.keySet()]) {
//            contactIds.add(roleContact.Contact__c);
//        }

        System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs contactIds: ' + contactIds);

        for (RoleContact__c roleContact : [
                SELECT Id, Contact__c, Role__c, Contact__r.Fonction__c, Contact__r.ServiceDepartement__c, Contact__r.MobilePhone, Contact__r.Phone, Contact__r.Fax, Contact__r.Email, Contact__r.Salutation, Contact__r.FirstName,
                        Contact__r.LastName, Contact__r.AccountId, Contact__r.TECH_SAP_Language__c, Contact__r.SAP_ID__c
                FROM RoleContact__c
                WHERE Contact__c in :contactIds
        ]) {

            System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs roleContact: ' + roleContact);

            if (!rolesByContactIds.containsKey(roleContact.Contact__c)) {
                rolesByContactIds.put(roleContact.Contact__c, new List<String>());
            }
            rolesByContactIds.get(roleContact.Contact__c).add(roleContact.Role__c);

        }


        // for (SalesAreaData__c sad : [SELECT Id, PFRegion__c, BusinessLine__c, LegalEntityName__c, SalesArea__c, LegalEntityCode__c FROM SalesAreaData__c WHERE Id in :sadIds]) {
        //     saIds.add(sad.SalesArea__c);
        //     sadByIds.put(sad.Id, sad);
        // }

        // for (Framework_Agreement__c fag : [SELECT Id, Organisation_Commerciale__c, ModeFacturationCD__c, ModeFacturationLD__c, ModeFacturationMD__c, ModeReglementCD__c, ModeReglementLD__c, ModeReglementMD__c FROM Framework_Agreement__c WHERE Compte__c in :accountsToSend AND Organisation_Commerciale__c in :saIds AND Active__c = true]) {
        //     agreementsBySaIds.put(fag.Organisation_Commerciale__c, fag);
        // }

        // System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs agreementsBySaIds: ' + agreementsBySaIds);

        // accountByIds = new Map<Id, Account>([
        //         SELECT Id, Ligne1__c, Ligne2__c, Ligne3__c, Ligne4__c, Ville__c, CodePostal__c, Province__c, DB_ID_Prefere__c, DB_Valeur_ID_Prefere__c, CurrencyIsoCode, Pays__c, CodePays__c, Tech_SAP_Id__c,
        //                 NumeroCompte__c, CategorieCompte__c, NomCommercial__c, DB_Description_activite__c, LangueTravail__c, DB_Email_Contact__c, DB_Forme_Juridique_Generale__c, Name, TECH_SAP_Language__c, DB_Valeur_Taxe__c, Name_2__c, Name_3__c, Code_de_gestion__c, Boite_postale__c, classification_fiscale_client__c
        //         FROM Account
        //         WHERE Id in :accountsToSend
        // ]);

        // System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs sadByIds: ' + sadByIds);
        // System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs sadIds: ' + sadIds);

        List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg> bpMessages = new List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg>();

        for (Account account : accsToSend.values()) {
            // Id oppyId = oppyIdsByAccountIds.get(accountId);
            // Id sadId = sadIdsByOppyIds.get(oppyId);

            // InvolvedStakeholder__c involvedStakeholder = steakHolderByByAccountIds.get(accountId);
            // SalesAreaData__c sad = sadByIds.get(sadId);
            // Opportunity oppy = oppiesToSend.get(oppyId);

            // System.debug('========================== Intf_AccountTriggerHandler sendB2BLinkedBPs accountByIds.get(accountId): ' + accountByIds.get(accountId));

            // bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg(oppy, accountByIds.get(accountId), involvedStakeholder, sad, agreementsBySaIds.get(sad.SalesArea__c), contactsByAccountIds.get(accountId), rolesByContactIds));
            bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg(new Opportunity(), account, new InvolvedStakeholder__c(), new SalesAreaData__c(), new Framework_Agreement__c(), contactsByAccountIds.get(account.Id), rolesByContactIds));
            System.debug('Intf_AccountTriggerHandler  bpMessages: ' + bpMessages);
        }

        if (!bpMessages.isEmpty()) {
            Intf_WebserviceCalloutBP intfWebserviceCalloutBP = new Intf_WebserviceCalloutBP();
            intfWebserviceCalloutBP.executeCallout(bpMessages);
        }

    }


    // private static void sendB2CLinkedBPs(List<Opportunity> oppiesToSend) {


    //     System.debug('========================== Intf_AccountTriggerHandler sendB2CLinkedBPs oppiesToSend: ' + oppiesToSend);

    //     Set<Id> b2cContactIds = new Set<Id>();
    //     Set<Id> sadIds = new Set<Id>();
    //     Map<Id, SalesAreaData__c> sadByIds = new Map<Id, SalesAreaData__c>();

    //     for (Opportunity opportunity : oppiesToSend) {
    //         b2cContactIds.add(opportunity.Contact_B2C__c);
    //         sadIds.add(opportunity.SalesAreaData__c);
    //     }

    //     sadByIds = new Map<Id, SalesAreaData__c>([SELECT Id, PFRegion__c, BusinessLine__c, LegalEntityName__c, SalesArea__c, LegalEntityCode__c FROM SalesAreaData__c WHERE Id in :sadIds]);

    //     Map<Id, Contact> contactsById = new Map<Id, Contact>([
    //             SELECT Salutation, FirstName, LastName, Email, Adresse__c, Adresse_Livraison__c, Ville_Facturation__c, Ville_Livraison__c, MobilePhone, Fax, SAP_ID__c,
    //                     Code_Postal_Facturation__c, Code_Postal_Livraison__c, Pays_Livraison__c, Pays_Facturation__c, Ligne1_Facturation__c, Ligne1_Livraison__c, ModedePaiement__c, TECH_SAP_Language__c,
    //                     PaysLivraison__c, PaysFacturation__c, Ligne_2_Facturation__c, Ligne_3_Facturation__c, Ligne2_Livraison__c, Ligne3_Livraison__c, classification_fiscale_client__c
    //             FROM Contact
    //             WHERE Id in :b2cContactIds
    //     ]);

    //     List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg> bpMessages = new List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg>();

    //     for (Opportunity opportunity : oppiesToSend) {
    //         SalesAreaData__c sad = sadByIds.get(opportunity.SalesAreaData__c);
    //         bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg(opportunity, contactsById.get(opportunity.Contact_B2C__c), sad));
    //     }

    //     if (!bpMessages.isEmpty()) {
    //         Intf_WebserviceCalloutBP intfWebserviceCalloutBP = new Intf_WebserviceCalloutBP();
    //         intfWebserviceCalloutBP.executeCallout(bpMessages);
    //     }

    // }
}