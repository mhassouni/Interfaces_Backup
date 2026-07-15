public with sharing class Intf_ContactTriggerHandler {
    private static final String DEFAULT_TRIGGERING_SYNC_STATUS = System.Label.Intf_Default_Oppy_BP_Status_Sync != null ? System.Label.Intf_Default_Oppy_BP_Status_Sync : '4 - Accord de principe';
    private static final String INTERFACE_NAME = 'Account_SAP';
    private static final Set<Id> accountIds = new Set<Id>();

    public without sharing class sendLikendBPsToSAP implements Intf_Framework_Triggers.Handler {
        public void handle() {

            List<Intf_Activation__mdt> interfaceActivations = new List<Intf_Activation__mdt>([SELECT Id, Active__c FROM Intf_Activation__mdt WHERE Interface_Name__c = :INTERFACE_NAME]);

            if (!Test.isRunningTest() && (interfaceActivations.isEmpty() || interfaceActivations[0].Active__c == false)) { return; }

            Map<Id, Contact> newContact = (Map<Id, Contact>)Trigger.newMap;
            Map<Id, Contact> oldContacts = (Map<Id, Contact>)Trigger.oldMap;
            List<Opportunity> b2cOppies = new List<Opportunity>();
            Map<Id, Opportunity> b2bOppies = new Map<Id, Opportunity>();
            List<Opportunity> oppsToUpdate = new List<Opportunity>();
            List<InvolvedStakeholder__c> involvedStakeholders = new List<InvolvedStakeholder__c>();
            Set<Id> oppId = new Set<Id>();
            Set<Id> contactId = new Set<Id>();
            Map<Id, Opportunity> oppByAccountIds = new Map<Id, Opportunity>();
            Map<Id, Contact> contactsB2BToSend = new Map<Id, Contact>();
            Map<Id, Contact> contactsB2CToSend = new Map<Id, Contact>();

            System.debug('========================== Intf_ContactTriggerHandler sendB2CLinkedBPs Intf_RecursiveValidator.isAlreadyDone(): ' + Intf_RecursiveValidator.isAlreadyDone());

            if (!Intf_RecursiveValidator.isAlreadyDone()) {
                for(Contact contc : newContact.values()){
                    Contact oldcontc = oldContacts.get(contc.Id);
                    System.debug('oldcontc.SAP_ID__c :' +oldcontc.SAP_ID__c );
                    System.debug('oldcontc.Id :' +oldcontc.Id );
                    if((oldcontc.SAP_ID__c != null && oldcontc.SAP_ID__c != '') && (oldcontc.Ligne1_Facturation__c != contc.Ligne1_Facturation__c ||
                        oldcontc.Salutation != contc.Salutation ||
                        oldcontc.LastName != contc.LastName ||
                        oldcontc.FirstName != contc.FirstName ||
                        oldcontc.Email != contc.Email ||
                        oldcontc.MobilePhone != contc.MobilePhone ||
                        oldcontc.ModedePaiement__c != contc.ModedePaiement__c ||
                        oldcontc.Ville_Facturation__c != contc.Ville_Facturation__c ||
                        oldcontc.Ville_Livraison__c != contc.Ville_Livraison__c ||
                        oldcontc.Code_Postal_Facturation__c != contc.Code_Postal_Facturation__c ||
                        oldcontc.Code_Postal_Livraison__c != contc.Code_Postal_Livraison__c ||
                        oldcontc.Ligne_2_Facturation__c != contc.Ligne_2_Facturation__c ||
                        oldcontc.Ligne_3_Facturation__c != contc.Ligne_3_Facturation__c ||
                        oldcontc.Ligne1_Livraison__c != contc.Ligne1_Livraison__c ||
                        oldcontc.Ligne2_Livraison__c != contc.Ligne2_Livraison__c ||
                        oldcontc.Ligne3_Livraison__c != contc.Ligne3_Livraison__c ||
                        oldcontc.Pays_Livraison__c != contc.Pays_Livraison__c ||
                        oldcontc.Pays_Facturation__c != contc.Pays_Facturation__c ||
                        oldcontc.PaysLivraison__c != contc.PaysLivraison__c ||
                        oldcontc.PaysFacturation__c != contc.PaysFacturation__c ||
                        oldcontc.Telephone_fixe__c != contc.Telephone_fixe__c ||
                        oldcontc.Fax != contc.Fax ||
                        oldcontc.Title != contc.Title ||
                        oldcontc.Role__c != contc.Role__c ||
                        oldcontc.classification_fiscale_client__c != contc.classification_fiscale_client__c)
                    ){
                        //contactId.add(contc.Id);
                        Id coRecTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Particulier_B2C').getRecordTypeId();
                        if(contc.RecordTypeId == coRecTypeId){
                            contactsB2CToSend.put(contc.Id, contc);
                        }else {
                            contactsB2BToSend.put(contc.Id, contc);
                        }
                    }
                }
                // if(!contactId.isEmpty()){
                //     List<AccountContactRelation> accountsContactRelation = [SELECT Id, AccountId, ContactId FROM AccountContactRelation WHERE ContactId in :contactId];
                //     for(AccountContactRelation accountContactRelation : accountsContactRelation) {
                //         if(accountContactRelation.AccountId != null) {
                //             accountIds.add(accountContactRelation.AccountId);
                //         }
                //     }

                //     System.debug('========================== Intf_ContactTriggerHandler sendB2CLinkedBPs accountIds: ' + accountIds);
                //     // involvedStakeholders = [SELECT Id, InvolvedAccount__c, Role__c, Opportunity__c, Opportunity__r.SalesAreaData__c, InvolvedAccount__r.OK_Interface__c, Opportunity__r.StageName FROM InvolvedStakeholder__c WHERE InvolvedAccount__c IN :accountIds];
                //     // System.debug('========================== Intf_ContactTriggerHandler sendB2CLinkedBPs involvedStakeholders: ' + involvedStakeholders);
                //     // for(InvolvedStakeholder__c involvedStakeholder : involvedStakeholders) {
                //     //     if(involvedStakeholder.Opportunity__c != null && (involvedStakeholder.Opportunity__r.StageName == DEFAULT_TRIGGERING_SYNC_STATUS || involvedStakeholder.Opportunity__r.StageName == '5 - Contrat signé')) {
                //     //         oopIdByinvolvedStakeholderIds.put(involvedStakeholder.InvolvedAccount__c, involvedStakeholder.Opportunity__c);
                //     //         // oppId.add(involvedStakeholder.Opportunity__c);
                //     //     }
                //     // }
                //     oppsToUpdate = [SELECT Id, StageName, Contact_B2C__c, CurrencyIsoCode, TypeContrat__c, SalesAreaData__c, AccountId FROM Opportunity WHERE AccountId IN :accountIds];
                //     System.debug('========================== Intf_ContactTriggerHandler sendB2CLinkedBPs oppsToUpdate: ' + oppsToUpdate);
                //     for (Opportunity opportunity : oppsToUpdate) {
                //         if (Opportunity.StageName == DEFAULT_TRIGGERING_SYNC_STATUS || opportunity.StageName == '5 - Contrat signé') {
                //             //Need to see if B2C or B2B Opportunity
                //             if(!oppByAccountIds.containsKey(opportunity.AccountId)){
                //                 oppByAccountIds.put(opportunity.AccountId, opportunity);
                //             }
                //             if(opportunity.Contact_B2C__c != null && oldContacts.keySet().contains(opportunity.Contact_B2C__c)){
                //                 oppByAccountIds.put(opportunity.AccountId, opportunity);
                //             }
                //         }
                //     }
                //     if(!oppByAccountIds.isEmpty()){
                //         for(Opportunity opportunity : oppByAccountIds.values()) {
                //             if(opportunity.Contact_B2C__c != null) {
                //                 //B2C
                //                 b2cOppies.add(opportunity);
                //             } else {
                //                 //B2B
                //                 b2bOppies.put(opportunity.Id, opportunity);
                //             }
                //         }
                //     }

                //     System.debug('========================== Intf_ContactTriggerHandler handle b2bOppies: ' + b2bOppies);
                //     System.debug('========================== Intf_ContactTriggerHandler handle b2cOppies: ' + b2cOppies);

                //     if (!contactsB2BToSend.isEmpty()) {
                //         sendB2BLinkedBPs(contactsB2BToSend);
                //     }
                //     if (!contactsB2CToSend.isEmpty()) {
                //         sendB2CLinkedBPs(contactsB2CToSend);
                //     }
                // }

                System.debug('========================== Intf_ContactTriggerHandler handle contactsB2BToSend: ' + contactsB2BToSend);
                System.debug('========================== Intf_ContactTriggerHandler handle contactsB2CToSend: ' + contactsB2CToSend);
                if (!contactsB2BToSend.isEmpty()) {
                    sendB2BLinkedBPs(contactsB2BToSend);
                }
                if (!contactsB2CToSend.isEmpty()) {
                    sendB2CLinkedBPs(contactsB2CToSend);
                }
                Intf_RecursiveValidator.setAlreadyDone();
            }
        }
    }

    private static void sendB2BLinkedBPs(Map<Id, Contact> contactsB2BToSend) {

        // Set<Id> accountsToSend = new Set<Id>();
        // Set<Id> sadIds = new Set<Id>();
        // Set<Id> saIds = new Set<Id>();
        // Map<Id, InvolvedStakeholder__c> steakHolderByByAccountIds = new Map<Id, InvolvedStakeholder__c>();
        // Map<Id, SalesAreaData__c> sadByIds = new Map<Id, SalesAreaData__c>();
        // Map<Id, Id> sadIdsByOppyIds = new Map<Id, Id>();
        // Map<Id, Id> oppyIdsByAccountIds = new Map<Id, Id>();
        
        // Map<Id, Framework_Agreement__c> agreementsBySaIds = new Map<Id, Framework_Agreement__c>();
        // Map<Id, Map<Id, Contact>> contactsByAccountIds = new Map<Id, Map<Id, Contact>>();
        Map<Id, Account> accountByIds = new Map<Id, Account>();
        Set<Id> accountIds = new Set<Id>();
        Map<Id, List<String>> rolesByContactIds = new Map<Id, List<String>>();
        Map<Id, Id> AccountIdsByContactIds = new Map<Id, Id>();

        // for (InvolvedStakeholder__c involvedStakeholder : [SELECT Id, InvolvedAccount__c, Role__c, Opportunity__c, Opportunity__r.SalesAreaData__c, InvolvedAccount__r.OK_Interface__c FROM InvolvedStakeholder__c WHERE Opportunity__c in :oppiesToSend.keySet() AND InvolvedAccount__c IN :accountIds]) {

        //     if (!involvedStakeholder.InvolvedAccount__r.OK_Interface__c) {
        //         accountsToSend.add(involvedStakeholder.InvolvedAccount__c);
        //         oppyIdsByAccountIds.put(involvedStakeholder.InvolvedAccount__c, involvedStakeholder.Opportunity__c);
        //         sadIds.add(involvedStakeholder.Opportunity__r.SalesAreaData__c);
        //         sadIdsByOppyIds.put(involvedStakeholder.Opportunity__c, involvedStakeholder.Opportunity__r.SalesAreaData__c);
        //         steakHolderByByAccountIds.put(involvedStakeholder.InvolvedAccount__c,  involvedStakeholder);
        //     }
        // }

        for (AccountContactRelation acr : [
                SELECT Id, Contact.Fonction__c, Contact.ServiceDepartement__c, Contact.Telephone_fixe__c,Contact.MobilePhone, Contact.Fax, Contact.Email, Contact.Salutation, Contact.FirstName, Contact.LastName, AccountId, Contact.TECH_SAP_Language__c, Contact.SAP_ID__c, ContactId
                FROM AccountContactRelation
                WHERE ContactId in :contactsB2BToSend.keySet()
        ]) {

            if (!AccountIdsByContactIds.containsKey(acr.ContactId)) {
                AccountIdsByContactIds.put(acr.ContactId, acr.AccountId);
            }

        //     contactsByAccountIds.get(acr.AccountId).put(acr.ContactId, acr.Contact);
            accountIds.add(acr.AccountId);
        }

        System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs contactsB2BToSend: ' + contactsB2BToSend);


//        for (RoleContact__c roleContact : [SELECT Id, Contact__c  FROM RoleContact__c WHERE Opportunite__c in :oppiesToSend.keySet()]) {
//            contactIds.add(roleContact.Contact__c);
//        }

        // System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs contactIds: ' + contactIds);

        for (RoleContact__c roleContact : [
                SELECT Id, Contact__c, Role__c,Contact__r.Telephone_fixe__c, Contact__r.Fonction__c, Contact__r.ServiceDepartement__c, Contact__r.MobilePhone, Contact__r.Fax, Contact__r.Email, Contact__r.Salutation, Contact__r.FirstName,
                        Contact__r.LastName, Contact__r.AccountId, Contact__r.TECH_SAP_Language__c, Contact__r.SAP_ID__c
                FROM RoleContact__c
                WHERE Contact__c in :contactsB2BToSend.keySet()
                AND (Role__c != 'Donneur d\'ordre secondaire' OR Role__c = null)
        ]) {

            System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs roleContact: ' + roleContact);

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

        // System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs agreementsBySaIds: ' + agreementsBySaIds);

        accountByIds = new Map<Id, Account>([
                SELECT Id,DB_Adresse_Code_Pays__c, Ligne1__c, Ligne2__c, Ligne3__c, Ligne4__c, Ville__c, CodePostal__c, Province__c, DB_ID_Prefere__c, DB_Valeur_ID_Prefere__c, CurrencyIsoCode, Pays__c,PaysExploitation__c, CodePays__c, Tech_SAP_Id__c, BillingCountryCode,
                        NumeroCompte__c, CategorieCompte__c, NomCommercial__c, DB_Description_activite__c, LangueTravail__c, DB_Email_Contact__c, DB_Forme_Juridique_Generale__c, Name, TECH_SAP_Language__c, DB_Valeur_Taxe__c, Name_2__c, Name_3__c, Code_de_gestion__c, Boite_postale__c, classification_fiscale_client__c, recordTypeId, DB_Autre_Identifiant_National__c,
            Ligne1Exploitation__c, Ligne2Exploitation__c, Ligne3Exploitation__c, Ligne4Exploitation__c,VilleExploitation__c, CodePostalExploitation__c, ProvinceExploitation__c
                FROM Account
                WHERE Id in :accountIds
        ]);

        // System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs sadByIds: ' + sadByIds);
        // System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs sadIds: ' + sadIds);

        List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerContactUpdateCompositeMsg> bpMessages = new List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerContactUpdateCompositeMsg>();

        // for (Id accountId : accountsToSend) {
        //     Id oppyId = oppyIdsByAccountIds.get(accountId);
        //     Id sadId = sadIdsByOppyIds.get(oppyId);

        //     InvolvedStakeholder__c involvedStakeholder = steakHolderByByAccountIds.get(accountId);
        //     SalesAreaData__c sad = sadByIds.get(sadId);
        //     Opportunity oppy = oppiesToSend.get(oppyId);

        //     System.debug('========================== Intf_ContactTriggerHandler sendB2BLinkedBPs accountByIds.get(accountId): ' + accountByIds.get(accountId));

        //     bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg(oppy, accountByIds.get(accountId), involvedStakeholder, sad, agreementsBySaIds.get(sad.SalesArea__c), contactsByAccountIds.get(accountId), rolesByContactIds));
        // }
        for(Contact cont : contactsB2BToSend.values()){
            Map<Id, Contact> contactToSend = new Map<Id, Contact>();
            contactToSend.put(cont.Id, cont);

            /*
             * Format composite dédié à l'update Contact B2B :
             * Compte_C = compte lié au contact, Compte_S = liste vide.
             */
            bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerContactUpdateCompositeMsg(accountByIds.get(AccountIdsByContactIds.get(cont.Id)), contactToSend, rolesByContactIds));
        }

        if (!bpMessages.isEmpty()) {
            Intf_WebserviceCalloutBP intfWebserviceCalloutBP = new Intf_WebserviceCalloutBP();
            intfWebserviceCalloutBP.executeCallout(bpMessages);
        }

    }


    private static void sendB2CLinkedBPs(Map<Id, Contact> contactsB2CToSend) {


        System.debug('========================== Intf_ContactTriggerHandler sendB2CLinkedBPs contactsB2CToSend: ' + contactsB2CToSend);

        // Set<Id> b2cContactIds = new Set<Id>();
        // Set<Id> sadIds = new Set<Id>();
        // Map<Id, SalesAreaData__c> sadByIds = new Map<Id, SalesAreaData__c>();

        // for (Opportunity opportunity : oppiesToSend) {
        //     b2cContactIds.add(opportunity.Contact_B2C__c);
        //     sadIds.add(opportunity.SalesAreaData__c);
        // }

        // sadByIds = new Map<Id, SalesAreaData__c>([SELECT Id, PFRegion__c, BusinessLine__c, LegalEntityName__c, SalesArea__c, LegalEntityCode__c FROM SalesAreaData__c WHERE Id in :sadIds]);

        // Map<Id, Contact> contactsById = new Map<Id, Contact>([
        //         SELECT Salutation, FirstName, LastName, Email, Adresse__c, Adresse_Livraison__c, Ville_Facturation__c, Ville_Livraison__c, MobilePhone, Fax, SAP_ID__c,
        //                 Code_Postal_Facturation__c, Code_Postal_Livraison__c, Pays_Livraison__c, Pays_Facturation__c, Ligne1_Facturation__c, Ligne1_Livraison__c, ModedePaiement__c, TECH_SAP_Language__c,
        //                 PaysLivraison__c, PaysFacturation__c, Ligne_2_Facturation__c, Ligne_3_Facturation__c, Ligne2_Livraison__c, Ligne3_Livraison__c, classification_fiscale_client__c
        //         FROM Contact
        //         WHERE Id in :b2cContactIds
        // ]);

        List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg> bpMessages = new List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg>();

        for (Contact cont : contactsB2CToSend.values()) {
            // SalesAreaData__c sad = sadByIds.get(opportunity.SalesAreaData__c);
            bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg(new Opportunity(), cont, new SalesAreaData__c()));
        }

        if (!bpMessages.isEmpty()) {
            Intf_WebserviceCalloutBP intfWebserviceCalloutBP = new Intf_WebserviceCalloutBP();
            intfWebserviceCalloutBP.executeCallout(bpMessages);
        }

    }
}