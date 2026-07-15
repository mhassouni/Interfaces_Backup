/**
 * Created by Michael on 20-03-24.
 */

public with sharing class Intf_OpportunityTriggerHandler {

    private static final String DEFAULT_TRIGGERING_SYNC_STATUS = System.Label.Intf_Default_Oppy_BP_Status_Sync != null ? System.Label.Intf_Default_Oppy_BP_Status_Sync : '4 - Accord de principe';
    private static final String INTERFACE_NAME = 'Account_SAP';

    /*
     * Constantes utilisées uniquement pour la construction du payload B2B.
     * Le Compte_C correspond au BP client / prospect.
     * Le Compte_S correspond au BP livré, basé sur un compte de type Compte_Site.
     */
    private static final String RECORD_TYPE_COMPTE_CLIENT = 'Compte_Client';
    private static final String RECORD_TYPE_PROSPECT = 'Prospect';
    private static final String RECORD_TYPE_COMPTE_SITE = 'Compte_Site';
    private static final String ROLE_LIVRE = 'Livré';

    public without sharing class sendLikendBPsToSAP implements Intf_Framework_Triggers.Handler {
        public void handle() {

            List<Intf_Activation__mdt> interfaceActivations = new List<Intf_Activation__mdt>([
                SELECT Id, Active__c
                FROM Intf_Activation__mdt
                WHERE Interface_Name__c = :INTERFACE_NAME
            ]);

            if (!Test.isRunningTest() && (interfaceActivations.isEmpty() || interfaceActivations[0].Active__c == false)) {
                return;
            }

            Map<Id, Opportunity> oldOppies = (Map<Id, Opportunity>)Trigger.oldMap;
            List<Opportunity> b2cOppies = new List<Opportunity>();
            Map<Id, Opportunity> b2bOppies = new Map<Id, Opportunity>();

            System.debug('========================== Intf_OpportunityTriggerHandler sendB2CLinkedBPs Intf_RecursiveValidator.isAlreadyDone(): ' + Intf_RecursiveValidator.isAlreadyDone());

            if (!Intf_RecursiveValidator.isAlreadyDone()) {

                /*
                 * Déclenchement de l'interface uniquement lorsque l'opportunité change de statut
                 * et atteint le statut configuré dans le label Intf_Default_Oppy_BP_Status_Sync.
                 * Par défaut, ce statut est "4 - Accord de principe".
                 */
                for (Opportunity opportunity : (List<Opportunity>)Trigger.new) {
                    if (opportunity.StageName != oldOppies.get(opportunity.Id).StageName && opportunity.StageName == DEFAULT_TRIGGERING_SYNC_STATUS) {
                        //Need to see if B2C or B2B Opportunity

                        if (opportunity.Contact_B2C__c != null) {
                            //B2C
//                            if (opportunity.Contact_B2C__r.OK_Interface__c) { //TODO reload contact info on the B2C to avoid sending oppies with OK Interface == false
                            b2cOppies.add(opportunity);
//                            }
                        } else {
                            //B2B
                            b2bOppies.put(opportunity.Id, opportunity);
                        }
                    }
                }

                System.debug('========================== Intf_OpportunityTriggerHandler handle b2bOppies: ' + b2bOppies);
                System.debug('========================== Intf_OpportunityTriggerHandler handle b2cOppies: ' + b2cOppies);

                if (!b2bOppies.isEmpty()) {
                    sendB2BLinkedBPs(b2bOppies);
                }
                if (!b2cOppies.isEmpty()) {
                    sendB2CLinkedBPs(b2cOppies);
                }

                Intf_RecursiveValidator.setAlreadyDone();
            }
        }
    }

    private static void sendB2BLinkedBPs(Map<Id, Opportunity> oppiesToSend) {

        /*
         * accountsToSend contient tous les comptes nécessaires à la construction du payload :
         * - Compte_C : BP client / prospect, envoyé avec ses contacts
         * - Compte_S : BP livré, envoyé uniquement si le DUNS est différent du Compte_C
         *
         * compteCIds est volontairement séparé, car les contacts doivent être récupérés
         * uniquement depuis le Compte_C, jamais depuis le Compte_S.
         */
        Set<Id> accountsToSend = new Set<Id>();
        Set<Id> compteCIds = new Set<Id>();
        Set<Id> sadIds = new Set<Id>();
        Set<Id> saIds = new Set<Id>();
        Set<Id> contactIds = new Set<Id>();

        /*
         * On conserve les stakeholders par opportunité afin de construire un payload composite :
         * {
         *   "Compte_C": { payload actuel complet avec Contacts },
         *   "Compte_S": [ { payload compte site sans Contacts }, ... ]
         * }
         */
        Map<Id, InvolvedStakeholder__c> compteCStakeholderByOppId = new Map<Id, InvolvedStakeholder__c>();
        Map<Id, List<InvolvedStakeholder__c>> compteSStakeholdersByOppId = new Map<Id, List<InvolvedStakeholder__c>>();

        Map<Id, SalesAreaData__c> sadByIds = new Map<Id, SalesAreaData__c>();
        Map<Id, Id> sadIdsByOppyIds = new Map<Id, Id>();
        Map<Id, Account> accountByIds = new Map<Id, Account>();
        Map<Id, Framework_Agreement__c> agreementsBySaIds = new Map<Id, Framework_Agreement__c>();
        Map<Id, Map<Id, Contact>> contactsByAccountIds = new Map<Id, Map<Id, Contact>>();
        Map<Id, List<String>> rolesByContactIds = new Map<Id, List<String>>();

        /*
         * Première lecture des stakeholders liés aux opportunités.
         *
         * On identifie ici :
         * - le Compte_C : compte client ou prospect
         * - les Comptes_S : comptes sites dont le rôle est "Livré"
         *
         * La comparaison DUNS n'est pas faite ici, car elle sera centralisée dans
         * Intf_BusinessPartnerSchemaBuilder.BusinessPartnerB2BCompositeMsg.
         */
        for (InvolvedStakeholder__c involvedStakeholder : [
            SELECT Id,
                   InvolvedAccount__c,
                   Role__c,
                   Opportunity__c,
                   Opportunity__r.SalesAreaData__c,
                   InvolvedAccount__r.Tech_SAP_Id__c,
                   InvolvedAccount__r.DB_DUNS_Number__c,
                   InvolvedAccount__r.DUNS_SITE__c,
                   InvolvedAccount__r.RecordType.DeveloperName
            FROM InvolvedStakeholder__c
            WHERE Opportunity__c IN :oppiesToSend.keySet()
            AND (Role__c != 'Donneur d’ordre secondaire' OR Role__c = null)
        ]) {

            if (involvedStakeholder.InvolvedAccount__c == null) {
                continue;
            }

            String accountRecordType = involvedStakeholder.InvolvedAccount__r.RecordType.DeveloperName;

            /*
             * Sélection du Compte_C.
             * Si un prospect et un compte client sont présents pour la même opportunité,
             * le compte client est priorisé.
             */
            if (isCompteCRecordType(accountRecordType)) {
                InvolvedStakeholder__c existingCompteCStakeholder = compteCStakeholderByOppId.get(involvedStakeholder.Opportunity__c);

                if (
                    existingCompteCStakeholder == null ||
                    (
                        existingCompteCStakeholder.InvolvedAccount__r.RecordType.DeveloperName == RECORD_TYPE_PROSPECT &&
                        accountRecordType == RECORD_TYPE_COMPTE_CLIENT
                    )
                ) {
                    compteCStakeholderByOppId.put(involvedStakeholder.Opportunity__c, involvedStakeholder);
                }
            }

            /*
             * Sélection des Comptes_S.
             * Le BP livré est représenté par un compte de type Compte_Site
             * avec le rôle "Livré" sur l'opportunité.
             * Plusieurs Comptes_S peuvent être envoyés pour une même opportunité.
             */
            if (
                accountRecordType == RECORD_TYPE_COMPTE_SITE &&
                involvedStakeholder.Role__c == ROLE_LIVRE
            ) {
                if (!compteSStakeholdersByOppId.containsKey(involvedStakeholder.Opportunity__c)) {
                    compteSStakeholdersByOppId.put(
                        involvedStakeholder.Opportunity__c,
                        new List<InvolvedStakeholder__c>()
                    );
                }

                compteSStakeholdersByOppId.get(involvedStakeholder.Opportunity__c).add(involvedStakeholder);
            }

            if (involvedStakeholder.Opportunity__r.SalesAreaData__c != null) {
                sadIds.add(involvedStakeholder.Opportunity__r.SalesAreaData__c);
                sadIdsByOppyIds.put(
                    involvedStakeholder.Opportunity__c,
                    involvedStakeholder.Opportunity__r.SalesAreaData__c
                );
            }
        }

        /*
         * accountsToSend contient les deux types de comptes à requêter.
         * compteCIds contient uniquement les comptes pour lesquels on doit récupérer les contacts
         * et les accords-cadres.
         */
        for (InvolvedStakeholder__c compteCStakeholder : compteCStakeholderByOppId.values()) {
            accountsToSend.add(compteCStakeholder.InvolvedAccount__c);
            compteCIds.add(compteCStakeholder.InvolvedAccount__c);
        }

        for (List<InvolvedStakeholder__c> compteSStakeholders : compteSStakeholdersByOppId.values()) {
            for (InvolvedStakeholder__c compteSStakeholder : compteSStakeholders) {
                accountsToSend.add(compteSStakeholder.InvolvedAccount__c);
            }
        }

        /*
         * Les contacts sont récupérés uniquement sur le Compte_C.
         * Le Compte_S ne doit pas contenir de section Contacts dans le payload.
         */
        for (AccountContactRelation acr : [
            SELECT Id,
                   Contact.Fonction__c,
                   Contact.ServiceDepartement__c,
                   Contact.Phone,
            Contact.Telephone_fixe__c ,
                   Contact.MobilePhone,
                   Contact.Fax,
                   Contact.Email,
                   Contact.Salutation,
                   Contact.FirstName,
                   Contact.LastName,
                   AccountId,
                   Contact.TECH_SAP_Language__c,
                   Contact.SAP_ID__c,
                   ContactId
            FROM AccountContactRelation
            WHERE AccountId IN :compteCIds
        ]) {

            if (!contactsByAccountIds.containsKey(acr.AccountId)) {
                contactsByAccountIds.put(acr.AccountId, new Map<Id, Contact>());
            }

            contactsByAccountIds.get(acr.AccountId).put(acr.ContactId, acr.Contact);
            contactIds.add(acr.ContactId);
        }

        System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs contactsByAccountIds: ' + contactsByAccountIds);
        System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs contactIds: ' + contactIds);

        /*
         * Les rôles contacts sont rattachés uniquement aux contacts du Compte_C,
         * car contactIds est alimenté depuis AccountContactRelation filtré sur compteCIds.
         *
         * Les valeurs Role__c sont dédoublonnées par contact avant l'envoi dans relCat.
         */
        for (RoleContact__c roleContact : [
            SELECT Id,
                   Contact__c,
                   Role__c,
                   Contact__r.Fonction__c,
                   Contact__r.ServiceDepartement__c,
                   Contact__r.MobilePhone,
                   Contact__r.Fax,
                   Contact__r.Email,
                   Contact__r.Salutation,
                   Contact__r.FirstName,
                   Contact__r.LastName,
                   Contact__r.AccountId,
                   Contact__r.TECH_SAP_Language__c,
                   Contact__r.SAP_ID__c
            FROM RoleContact__c
            WHERE Contact__c IN :contactIds
        ]) {

            System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs roleContact: ' + roleContact);

            if (roleContact.Contact__c == null || String.isBlank(roleContact.Role__c)) {
                continue;
            }

            if (!rolesByContactIds.containsKey(roleContact.Contact__c)) {
                rolesByContactIds.put(roleContact.Contact__c, new List<String>());
            }

            if (!rolesByContactIds.get(roleContact.Contact__c).contains(roleContact.Role__c)) {
                rolesByContactIds.get(roleContact.Contact__c).add(roleContact.Role__c);
            }
        }

        for (SalesAreaData__c sad : [
            SELECT Id,
                   PFRegion__c,
                   BusinessLine__c,
                   LegalEntityName__c,
                   SalesArea__c,
                   LegalEntityCode__c
            FROM SalesAreaData__c
            WHERE Id IN :sadIds
        ]) {
            saIds.add(sad.SalesArea__c);
            sadByIds.put(sad.Id, sad);
        }

        /*
         * Les accords-cadres restent rattachés au Compte_C.
         * Le Compte_S est un BP livré : il ne porte pas les contacts ni la relation accord-cadre.
         */
        for (Framework_Agreement__c fag : [
            SELECT Id,
                   Organisation_Commerciale__c,
                   ModeFacturationCD__c,
                   ModeFacturationLD__c,
                   ModeFacturationMD__c,
                   ModeReglementCD__c,
                   ModeReglementLD__c,
                   ModeReglementMD__c
            FROM Framework_Agreement__c
            WHERE Compte__c IN :compteCIds
            AND Organisation_Commerciale__c IN :saIds
            AND Active__c = true
        ]) {
            agreementsBySaIds.put(fag.Organisation_Commerciale__c, fag);
        }

        System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs agreementsBySaIds: ' + agreementsBySaIds);

        /*
         * Requête complète des comptes nécessaires au payload.
         * Les champs DB_DUNS_Number__c et DUNS_SITE__c sont nécessaires pour appliquer
         * la déduplication métier dans le builder :
         * - même DUNS : Compte_S non envoyé
         * - DUNS différent : Compte_S alimenté dans la liste Compte_S
         */
        accountByIds = new Map<Id, Account>([
            SELECT Id,
                   Ligne1__c,
                   Ligne2__c,
                   Ligne3__c,
                   Ligne4__c,
                   Ville__c,
                   CodePostal__c,
                   Province__c,
                   DB_ID_Prefere__c,
                   DB_Autre_Identifiant_National__c,
                   DB_Valeur_ID_Prefere__c,
                   CurrencyIsoCode,
                   Pays__c,
                   CodePays__c,
                   Tech_SAP_Id__c,
                   BillingCountryCode,
                   NumeroCompte__c,
                   CategorieCompte__c,
                   NomCommercial__c,
                   DB_Description_activite__c,
                   LangueTravail__c,
                   DB_Email_Contact__c,
                   DB_Forme_Juridique_Generale__c,
                   Name,
                   TECH_SAP_Language__c,
                   DB_Valeur_Taxe__c,
                   Name_2__c,
                   Name_3__c,
                   Code_de_gestion__c,
                   Boite_postale__c,
                   classification_fiscale_client__c,
                   Ligne1Exploitation__c,
                   Ligne2Exploitation__c,
                   Ligne3Exploitation__c,
                   Ligne4Exploitation__c,
                   VilleExploitation__c,
                   CodePostalExploitation__c,
                   PaysExploitation__c,
                   ProvinceExploitation__c,
                   RecordType.DeveloperName,
                   RecordTypeId,
                   DB_Adresse_Code_Pays__c,
                   DB_DUNS_Number__c,
                   DUNS_SITE__c
            FROM Account
            WHERE Id IN :accountsToSend
        ]);

        System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs sadByIds: ' + sadByIds);
        System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs sadIds: ' + sadIds);

        /*
         * Construction du payload B2B composite par opportunité :
         * {
         *      "Compte_C": payload actuel complet avec contacts,
         *      "Compte_S": [ payload compte site sans contacts, ... ]
         * }
         */
        /*
         * IMPORTANT : on type explicitement la liste en BusinessPartnerB2BCompositeMsg.
         * Objectif : garantir que le chemin B2B sérialise toujours le format composite :
         * {
         *   "sapId": "...",
         *   "salesforceId": "...",
         *   "messid": "...",
         *   "Compte_C": { ... },
         *   "Compte_S": [] ou [ ... ]
         * }
         *
         * Ne pas utiliser List<Object> ici afin d'éviter toute ambiguïté/fallback
         * vers le format BusinessPartnerMsg plat.
         */
        List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerB2BCompositeMsg> bpMessages =
            new List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerB2BCompositeMsg>();

        for (Id oppyId : oppiesToSend.keySet()) {
            InvolvedStakeholder__c compteCStakeholder = compteCStakeholderByOppId.get(oppyId);

            /*
             * Sans Compte_C, le payload principal n'est pas fiable.
             * On ignore donc l'opportunité plutôt que d'envoyer un message incomplet.
             */
            if (compteCStakeholder == null) {
                System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs skipped Opportunity without Compte_C: ' + oppyId);
                continue;
            }

            Account compteC = accountByIds.get(compteCStakeholder.InvolvedAccount__c);

            if (compteC == null) {
                System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs skipped Opportunity because Compte_C was not queried: ' + oppyId);
                continue;
            }

            List<InvolvedStakeholder__c> compteSStakeholders = compteSStakeholdersByOppId.get(oppyId);
            if (compteSStakeholders == null) {
                compteSStakeholders = new List<InvolvedStakeholder__c>();
            }

            List<Account> comptesS = new List<Account>();
            Set<Id> compteSIdsAlreadyAdded = new Set<Id>();

            for (InvolvedStakeholder__c compteSStakeholder : compteSStakeholders) {
                if (
                    compteSStakeholder.InvolvedAccount__c != null &&
                    !compteSIdsAlreadyAdded.contains(compteSStakeholder.InvolvedAccount__c) &&
                    accountByIds.containsKey(compteSStakeholder.InvolvedAccount__c)
                ) {
                    comptesS.add(accountByIds.get(compteSStakeholder.InvolvedAccount__c));
                    compteSIdsAlreadyAdded.add(compteSStakeholder.InvolvedAccount__c);
                }
            }

            Id sadId = sadIdsByOppyIds.get(oppyId);
            SalesAreaData__c sad = sadId == null ? null : sadByIds.get(sadId);
            Opportunity oppy = oppiesToSend.get(oppyId);

            Framework_Agreement__c frameworkAgreement = null;
            if (sad != null && sad.SalesArea__c != null) {
                frameworkAgreement = agreementsBySaIds.get(sad.SalesArea__c);
            }

            Map<Id, Contact> contactsForCompteC = contactsByAccountIds.get(compteC.Id);
            if (contactsForCompteC == null) {
                contactsForCompteC = new Map<Id, Contact>();
            }

            System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs compteC: ' + compteC);
            System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs comptesS: ' + comptesS);

            Boolean shouldSendPayload = shouldSendB2BPayload(compteC, comptesS);

            if (!shouldSendPayload) {
                System.debug(
                    '========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs skipped Opportunity because no BP needs SAP sync: ' + oppyId
                );
                continue;
            }

            /*
             * Dès qu'un appel SAP est nécessaire, on inclut toujours le Compte_C.
             * La décision d'alimenter ou non chaque Compte_S est portée par le builder.
             * Cela permet de garder la règle de déduplication DUNS au plus près
             * de la construction du JSON.
             */
            bpMessages.add(
                new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerB2BCompositeMsg(
                    oppy,
                    compteC,
                    comptesS,
                    compteCStakeholder,
                    compteSStakeholders,
                    sad,
                    frameworkAgreement,
                    contactsForCompteC,
                    rolesByContactIds
                )
            );
        }

        System.debug('========================== Intf_OpportunityTriggerHandler sendB2BLinkedBPs compositePayload: ' + JSON.serializePretty(bpMessages));

        if (!bpMessages.isEmpty()) {
            Intf_WebserviceCalloutBP intfWebserviceCalloutBP = new Intf_WebserviceCalloutBP();
            intfWebserviceCalloutBP.executeCallout(bpMessages);
        }
    }

    /*
     * Un Compte_C peut être un compte client déjà créé dans SAP
     * ou un prospect qui doit être synchronisé comme BP client.
     */
    private static Boolean isCompteCRecordType(String recordTypeDeveloperName) {
        return recordTypeDeveloperName == RECORD_TYPE_COMPTE_CLIENT ||
               recordTypeDeveloperName == RECORD_TYPE_PROSPECT;
    }

    /*
     * Règle de déclenchement B2B :
     * - si le Compte_C n'a pas de SAP ID, on envoie la payload ;
     * - si le Compte_C a déjà un SAP ID, on envoie seulement si au moins un Compte_S
     *   doit être créé dans SAP.
     *
     * Dès qu'un appel est nécessaire, le Compte_C est toujours inclus dans la payload
     * afin que Talend ait le contexte du donneur d'ordre.
     */
    private static Boolean shouldSendB2BPayload(Account compteC, List<Account> comptesS) {
        if (compteC == null) {
            return false;
        }

        if (String.isBlank(compteC.Tech_SAP_Id__c)) {
            return true;
        }

        if (comptesS == null || comptesS.isEmpty()) {
            return false;
        }

        for (Account compteS : comptesS) {
            if (shouldSendCompteS(compteC, compteS)) {
                return true;
            }
        }

        return false;
    }

    /*
     * Un Compte_S est envoyé uniquement s'il n'a pas encore de SAP ID
     * et s'il ne correspond pas au même DUNS que le Compte_C.
     */
    private static Boolean shouldSendCompteS(Account compteC, Account compteS) {
        if (compteC == null || compteS == null) {
            return false;
        }

        if (String.isNotBlank(compteS.Tech_SAP_Id__c)) {
            return false;
        }

        return !hasSameDuns(compteC, compteS);
    }

    private static Boolean hasSameDuns(Account compteC, Account compteS) {
        String dunsCompteC = normalizeDuns(compteC.DB_DUNS_Number__c);
        String dunsCompteS = normalizeDuns(compteS.DUNS_SITE__c);

        if (String.isBlank(dunsCompteC) || String.isBlank(dunsCompteS)) {
            return false;
        }

        return dunsCompteC == dunsCompteS;
    }

    private static String normalizeDuns(String duns) {
        return String.isBlank(duns) ? null : duns.trim();
    }

    private static void sendB2CLinkedBPs(List<Opportunity> oppiesToSend) {

        System.debug('========================== Intf_OpportunityTriggerHandler sendB2CLinkedBPs oppiesToSend: ' + oppiesToSend);

        Set<Id> b2cContactIds = new Set<Id>();
        Set<Id> sadIds = new Set<Id>();
        Map<Id, SalesAreaData__c> sadByIds = new Map<Id, SalesAreaData__c>();

        for (Opportunity opportunity : oppiesToSend) {
            b2cContactIds.add(opportunity.Contact_B2C__c);
            sadIds.add(opportunity.SalesAreaData__c);
        }

        sadByIds = new Map<Id, SalesAreaData__c>([
            SELECT Id,
                   PFRegion__c,
                   BusinessLine__c,
                   LegalEntityName__c,
                   SalesArea__c,
                   LegalEntityCode__c
            FROM SalesAreaData__c
            WHERE Id IN :sadIds
        ]);

        Map<Id, Contact> contactsById = new Map<Id, Contact>([
            SELECT Salutation,
                   FirstName,
                   LastName,
                   Email,
                   Phone,
            		Telephone_fixe__c ,
                   Adresse__c,
                   Adresse_Livraison__c,
                   Ville_Facturation__c,
                   Ville_Livraison__c,
                   MobilePhone,
                   Fax,
                   SAP_ID__c,
                   Code_Postal_Facturation__c,
                   Code_Postal_Livraison__c,
                   Pays_Livraison__c,
                   Pays_Facturation__c,
                   Ligne1_Facturation__c,
                   Ligne1_Livraison__c,
                   ModedePaiement__c,
                   TECH_SAP_Language__c,
                   PaysLivraison__c,
                   PaysFacturation__c,
                   Ligne_2_Facturation__c,
                   Ligne_3_Facturation__c,
                   Ligne2_Livraison__c,
                   Ligne3_Livraison__c,
                   classification_fiscale_client__c,
            		ID_national_1_type__c,
            		ID_national_1_Valeur__c
            FROM Contact
            WHERE Id IN :b2cContactIds
        ]);

        List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg> bpMessages = new List<Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg>();

        for (Opportunity opportunity : oppiesToSend) {
            SalesAreaData__c sad = sadByIds.get(opportunity.SalesAreaData__c);
            bpMessages.add(new Intf_BusinessPartnerSchemaBuilder.BusinessPartnerMsg(opportunity, contactsById.get(opportunity.Contact_B2C__c), sad));
        }

        if (!bpMessages.isEmpty()) {
            Intf_WebserviceCalloutBP intfWebserviceCalloutBP = new Intf_WebserviceCalloutBP();
            intfWebserviceCalloutBP.executeCallout(bpMessages);
        }
    }
}