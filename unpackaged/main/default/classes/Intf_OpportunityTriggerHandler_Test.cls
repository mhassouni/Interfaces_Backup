/**
 * Created by Michael on 05-05-24.
 */

@IsTest
private class Intf_OpportunityTriggerHandler_Test {

    @TestSetup
    static void setupData() {

        LegalEntity__c le = new LegalEntity__c(
            Name = 'Petit Forestier Location',
            LegalEntityCode__c = 'PFLO',
            Active__c = true
        );
        insert le;

        SalesArea__c sa = new SalesArea__c(
            Name = 'test',
            LegalEntity__c = le.Id,
            BusinessLine__c = 'Véhicules Frigorifiques',
            Brand__c = 'Petit Forestier',
            Country__c = 'FRANCE'
        );
        insert sa;

        Id accountProspectRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Prospect')
            .getRecordTypeId();

        Id accountSiteRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Compte_Site')
            .getRecordTypeId();

        Id accountB2CRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Particulier_B2C')
            .getRecordTypeId();

        Id contactB2BRtId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Contact_Commercial')
            .getRecordTypeId();

        Id contactB2CRtId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Particulier_B2C')
            .getRecordTypeId();

        Id opportunityRtCPQ = Schema.SObjectType.Opportunity
            .getRecordTypeInfosByDeveloperName()
            .get('Opportunity_CPQ_LD')
            .getRecordTypeId();

        /*
         * Données B2B - Cas 1
         * Objectif : couvrir le chemin où le Compte_C n'a pas encore de SAP ID.
         */
        Account accountB2B = new Account(
            Name = 'Agence Test B2B',
            Tech_SAP_Id__c = null,
            RecordTypeId = accountProspectRtId,
            DB_DUNS_Number__c = '111111111',
            Pays__c = 'FRANCE'
        );
        insert accountB2B;

        Account accountSiteB2B = new Account(
            Name = 'Compte site Test B2B',
            Tech_SAP_Id__c = null,
            RecordTypeId = accountSiteRtId,
            ParentId = accountB2B.Id,
            DUNS_SITE__c = '222222222',
            Pays__c = 'FRANCE'
        );
        insert accountSiteB2B;

        SalesAreaData__c sadB2B = new SalesAreaData__c(
            Account__c = accountB2B.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2B;

        Contact contactB2B = new Contact(
            FirstName = 'Monsieur',
            LastName = 'Contact B2B',
            MobilePhone = '063456884',
            Telephone_fixe__c = '0123456789',
            Email = 'contact.b2b@test.test',
            AccountId = accountB2B.Id,
            RecordTypeId = contactB2BRtId,
            Fonction__c = 'Particulier',
            ServiceDepartement__c = 'Commerce',
            TECH_SAP_Language__c = 'FR',
            SAP_ID__c = 'SAPCONTACT123'
        );
        insert contactB2B;

        Opportunity oppyB2B = new Opportunity(
            AccountId = accountB2B.Id,
            RecordTypeId = opportunityRtCPQ,
            Name = 'Oppy B2B Test',
            CloseDate = Date.today().addDays(5),
            StageName = '1 - Opportunité créée',
            SalesAreaData__c = sadB2B.Id
        );
        insert oppyB2B;

        InvolvedStakeholder__c involvedStakeholderCompteC = new InvolvedStakeholder__c(
            InvolvedAccount__c = accountB2B.Id,
            Opportunity__c = oppyB2B.Id,
            Role__c = 'Livré'
        );
        insert involvedStakeholderCompteC;

        InvolvedStakeholder__c involvedStakeholderCompteS = new InvolvedStakeholder__c(
            InvolvedAccount__c = accountSiteB2B.Id,
            Opportunity__c = oppyB2B.Id,
            Role__c = 'Livré'
        );
        insert involvedStakeholderCompteS;

        RoleContact__c roleContactB2B = new RoleContact__c(
            Contact__c = contactB2B.Id,
            CompteOpportunite__c = accountB2B.Id,
            Opportunite__c = oppyB2B.Id,
            Role__c = 'Payeur'
        );
        insert roleContactB2B;

        /*
         * Données B2B - Cas 2
         * Objectif : couvrir shouldSendCompteS / hasSameDuns / normalizeDuns.
         *
         * Cas testé :
         * - Compte_C déjà synchronisé SAP
         * - Compte_S pas encore synchronisé SAP
         * - DUNS différent
         */
        Account accountB2BWithSap = new Account(
            Name = 'Agence Test B2B With SAP',
            Tech_SAP_Id__c = 'SAP_EXISTING_123',
            RecordTypeId = accountProspectRtId,
            DB_DUNS_Number__c = '333333333',
            Pays__c = 'FRANCE'
        );
        insert accountB2BWithSap;

        Account accountSiteB2BWithoutSap = new Account(
            Name = 'Compte site Test B2B Without SAP',
            Tech_SAP_Id__c = null,
            RecordTypeId = accountSiteRtId,
            ParentId = accountB2BWithSap.Id,
            DUNS_SITE__c = '444444444',
            Pays__c = 'FRANCE'
        );
        insert accountSiteB2BWithoutSap;

        SalesAreaData__c sadB2BWithSap = new SalesAreaData__c(
            Account__c = accountB2BWithSap.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2BWithSap;

        Contact contactB2BWithSap = new Contact(
            FirstName = 'Monsieur',
            LastName = 'Contact B2B With SAP',
            MobilePhone = '063456886',
            Telephone_fixe__c = '0123456791',
            Email = 'contact.b2b.withsap@test.test',
            AccountId = accountB2BWithSap.Id,
            RecordTypeId = contactB2BRtId,
            Fonction__c = 'Particulier',
            ServiceDepartement__c = 'Commerce',
            TECH_SAP_Language__c = 'FR',
            SAP_ID__c = 'SAPCONTACT456'
        );
        insert contactB2BWithSap;

        Opportunity oppyB2BWithSap = new Opportunity(
            AccountId = accountB2BWithSap.Id,
            RecordTypeId = opportunityRtCPQ,
            Name = 'Oppy B2B With SAP Test',
            CloseDate = Date.today().addDays(5),
            StageName = '1 - Opportunité créée',
            SalesAreaData__c = sadB2BWithSap.Id
        );
        insert oppyB2BWithSap;

        InvolvedStakeholder__c involvedStakeholderCompteCWithSap = new InvolvedStakeholder__c(
            InvolvedAccount__c = accountB2BWithSap.Id,
            Opportunity__c = oppyB2BWithSap.Id,
            Role__c = 'Livré'
        );
        insert involvedStakeholderCompteCWithSap;

        InvolvedStakeholder__c involvedStakeholderCompteSWithoutSap = new InvolvedStakeholder__c(
            InvolvedAccount__c = accountSiteB2BWithoutSap.Id,
            Opportunity__c = oppyB2BWithSap.Id,
            Role__c = 'Livré'
        );
        insert involvedStakeholderCompteSWithoutSap;

        RoleContact__c roleContactB2BWithSap = new RoleContact__c(
            Contact__c = contactB2BWithSap.Id,
            CompteOpportunite__c = accountB2BWithSap.Id,
            Opportunite__c = oppyB2BWithSap.Id,
            Role__c = 'Payeur'
        );
        insert roleContactB2BWithSap;

        /*
         * Données B2C
         */
        Account accountB2C = new Account(
            Name = 'Agence Test B2C',
            Tech_SAP_Id__c = 'SAPB2C1234',
            RecordTypeId = accountB2CRtId,
            Pays__c = 'FRANCE'
        );
        insert accountB2C;

        SalesAreaData__c sadB2C = new SalesAreaData__c(
            Account__c = accountB2C.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2C;

        Contact contactB2C = new Contact(
            FirstName = 'Monsieur',
            LastName = 'Contact B2C',
            MobilePhone = '063456885',
            Telephone_fixe__c = '0123456790',
            Email = 'contact.b2c@test.test',
            AccountId = accountB2C.Id,
            RecordTypeId = contactB2CRtId,
            Fonction__c = 'Particulier',
            PaysFacturation__c = 'FRANCE',
            PaysLivraison__c = 'FRANCE',
            Ligne1_Facturation__c = 'Adresse facturation',
            Ville_Facturation__c = 'Paris',
            Code_Postal_Facturation__c = '75001',
            Ligne1_Livraison__c = 'Adresse livraison',
            Ville_Livraison__c = 'Paris',
            Code_Postal_Livraison__c = '75001',
            TECH_SAP_Language__c = 'FR',
            SAP_ID__c = 'SAPCONTACTB2C123'
        );
        insert contactB2C;

        Opportunity oppyB2C = new Opportunity(
            AccountId = accountB2C.Id,
            Name = 'Oppy B2C Test',
            CloseDate = Date.today().addDays(5),
            StageName = '1 - Opportunité créée',
            SalesAreaData__c = sadB2C.Id
        );
        insert oppyB2C;
    }

    @IsTest
    static void testB2BBehavior() {

        Opportunity oppy = [
            SELECT Id, StageName
            FROM Opportunity
            WHERE Name = 'Oppy B2B Test'
            LIMIT 1
        ];

        List<InvolvedStakeholder__c> stakeholders = [
            SELECT Id,
                   InvolvedAccount__c,
                   InvolvedAccount__r.Name,
                   InvolvedAccount__r.RecordType.DeveloperName,
                   InvolvedAccount__r.Tech_SAP_Id__c,
                   InvolvedAccount__r.DB_DUNS_Number__c,
                   InvolvedAccount__r.DUNS_SITE__c,
                   Role__c,
                   Opportunity__c
            FROM InvolvedStakeholder__c
            WHERE Opportunity__c = :oppy.Id
        ];

        System.debug('============== TEST B2B stakeholders: ' + stakeholders);

        System.assertEquals(
            2,
            stakeholders.size(),
            'Le test B2B doit avoir 2 stakeholders : Compte_C + Compte_S.'
        );

        Boolean hasCompteC = false;
        Boolean hasCompteS = false;

        for (InvolvedStakeholder__c stakeholder : stakeholders) {
            if (
                stakeholder.InvolvedAccount__r.RecordType.DeveloperName == 'Prospect' ||
                stakeholder.InvolvedAccount__r.RecordType.DeveloperName == 'Compte_Client'
            ) {
                hasCompteC = true;
            }

            if (
                stakeholder.InvolvedAccount__r.RecordType.DeveloperName == 'Compte_Site' &&
                stakeholder.Role__c == 'Livré'
            ) {
                hasCompteS = true;
            }
        }

        System.assertEquals(
            true,
            hasCompteC,
            'Le test B2B doit avoir un stakeholder Compte_C avec RecordType Prospect ou Compte_Client.'
        );

        System.assertEquals(
            true,
            hasCompteS,
            'Le test B2B doit avoir un stakeholder Compte_S avec RecordType Compte_Site et Role__c = Livré.'
        );

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        oppy.StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync;
        update oppy;

        Test.stopTest();

        List<Interface_monitoring__c> interfaceMonitorings = [
            SELECT Id,
                   Status__c,
                   Status_Code__c,
                   OutgoingMessage__c,
                   ResponseMessage__c,
                   CreatedDate
            FROM Interface_monitoring__c
        ];

        System.debug('============== TEST B2B interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé pour le payload B2B composite.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_C'),
            'Le payload B2B doit contenir la section Compte_C.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_S'),
            'Le payload B2B doit contenir la section Compte_S.'
        );
    }

    @IsTest
    static void testB2BBehaviorCompteCAlreadySapAndCompteSWithoutSap() {

        Opportunity oppy = [
            SELECT Id, StageName
            FROM Opportunity
            WHERE Name = 'Oppy B2B With SAP Test'
            LIMIT 1
        ];

        List<InvolvedStakeholder__c> stakeholders = [
            SELECT Id,
                   InvolvedAccount__c,
                   InvolvedAccount__r.Name,
                   InvolvedAccount__r.RecordType.DeveloperName,
                   InvolvedAccount__r.Tech_SAP_Id__c,
                   InvolvedAccount__r.DB_DUNS_Number__c,
                   InvolvedAccount__r.DUNS_SITE__c,
                   Role__c,
                   Opportunity__c
            FROM InvolvedStakeholder__c
            WHERE Opportunity__c = :oppy.Id
        ];

        System.debug('============== TEST B2B WITH SAP stakeholders: ' + stakeholders);

        System.assertEquals(
            2,
            stakeholders.size(),
            'Le test B2B With SAP doit avoir 2 stakeholders : Compte_C + Compte_S.'
        );

        Boolean hasCompteCWithSap = false;
        Boolean hasCompteSWithoutSap = false;

        for (InvolvedStakeholder__c stakeholder : stakeholders) {
            if (
                stakeholder.InvolvedAccount__r.RecordType.DeveloperName == 'Prospect' &&
                stakeholder.InvolvedAccount__r.Tech_SAP_Id__c == 'SAP_EXISTING_123'
            ) {
                hasCompteCWithSap = true;
            }

            if (
                stakeholder.InvolvedAccount__r.RecordType.DeveloperName == 'Compte_Site' &&
                stakeholder.Role__c == 'Livré' &&
                String.isBlank(stakeholder.InvolvedAccount__r.Tech_SAP_Id__c)
            ) {
                hasCompteSWithoutSap = true;
            }
        }

        System.assertEquals(
            true,
            hasCompteCWithSap,
            'Le test doit avoir un Compte_C déjà synchronisé SAP.'
        );

        System.assertEquals(
            true,
            hasCompteSWithoutSap,
            'Le test doit avoir un Compte_S sans SAP ID.'
        );

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        oppy.StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync;
        update oppy;

        Test.stopTest();

        List<Interface_monitoring__c> interfaceMonitorings = [
            SELECT Id,
                   Status__c,
                   Status_Code__c,
                   OutgoingMessage__c,
                   ResponseMessage__c,
                   CreatedDate
            FROM Interface_monitoring__c
        ];

        System.debug('============== TEST B2B WITH SAP interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé quand le Compte_C existe déjà dans SAP mais qu’un Compte_S doit être créé.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_C'),
            'Le payload doit contenir la section Compte_C.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_S'),
            'Le payload doit contenir la section Compte_S.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('SAP_EXISTING_123'),
            'Le payload doit contenir le SAP ID existant du Compte_C.'
        );
    }

    @IsTest
    static void testB2CBehavior() {

        Contact contact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Contact B2C'
            LIMIT 1
        ];

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Opportunity oppy = [
            SELECT Id, StageName, Contact_B2C__c
            FROM Opportunity
            WHERE Name = 'Oppy B2C Test'
            LIMIT 1
        ];

        oppy.StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync;
        oppy.Contact_B2C__c = contact.Id;
        update oppy;

        Test.stopTest();

        List<Interface_monitoring__c> interfaceMonitorings = [
            SELECT Id,
                   Status__c,
                   Status_Code__c,
                   OutgoingMessage__c,
                   ResponseMessage__c,
                   CreatedDate
            FROM Interface_monitoring__c
        ];

        System.debug('============== TEST B2C interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé pour le payload B2C.'
        );
    }
}