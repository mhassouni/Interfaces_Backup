@IsTest
private class Intf_ContactTriggerHandler_Test {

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

        /*
         * Compte B2B avec RoleContact
         */
        Account accountB2BWithRole = new Account(
            Name = 'Agence Test B2B With Role',
            Tech_SAP_Id__c = 'SAP1234',
            Pays__c = 'FRANCE',
            DB_DUNS_Number__c = '111111111',
            RecordTypeId = accountProspectRtId
        );
        insert accountB2BWithRole;

        SalesAreaData__c sadB2BWithRole = new SalesAreaData__c(
            Account__c = accountB2BWithRole.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2BWithRole;

        Contact contactB2BWithRole = new Contact(
            FirstName = 'Monsieur',
            LastName = 'Contact B2B With Role',
            MobilePhone = '0612345678',
            Telephone_fixe__c = '0123456789',
            Email = 'b2b.withrole@test.test',
            AccountId = accountB2BWithRole.Id,
            RecordTypeId = contactB2BRtId,
            Fonction__c = 'Particulier',
            ServiceDepartement__c = 'Commerce',
            TECH_SAP_Language__c = 'FR',
            SAP_ID__c = 'SAPCONTACTB2BROLE'
        );
        insert contactB2BWithRole;

        Opportunity oppyB2BWithRole = new Opportunity(
            AccountId = accountB2BWithRole.Id,
            Name = 'Oppy B2B With Role Test',
            CloseDate = Date.today().addDays(5),
            SalesAreaData__c = sadB2BWithRole.Id,
            StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync
        );
        insert oppyB2BWithRole;

        RoleContact__c roleContactB2B = new RoleContact__c(
            Contact__c = contactB2BWithRole.Id,
            CompteOpportunite__c = accountB2BWithRole.Id,
            Opportunite__c = oppyB2BWithRole.Id,
            Role__c = 'Payeur'
        );
        insert roleContactB2B;

        /*
         * Compte B2B sans RoleContact
         * Objectif : couvrir includeContactsWithoutRoleContact = true
         * via BusinessPartnerContactUpdateCompositeMsg.
         */
        Account accountB2BWithoutRole = new Account(
            Name = 'Agence Test B2B Without Role',
            Tech_SAP_Id__c = 'SAP5678',
            Pays__c = 'FRANCE',
            DB_DUNS_Number__c = '222222222',
            RecordTypeId = accountProspectRtId
        );
        insert accountB2BWithoutRole;

        SalesAreaData__c sadB2BWithoutRole = new SalesAreaData__c(
            Account__c = accountB2BWithoutRole.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2BWithoutRole;

        Contact contactB2BWithoutRole = new Contact(
            FirstName = 'Monsieur',
            LastName = 'Contact B2B Without Role',
            MobilePhone = '0612345679',
            Telephone_fixe__c = '0123456799',
            Email = 'b2b.withoutrole@test.test',
            AccountId = accountB2BWithoutRole.Id,
            RecordTypeId = contactB2BRtId,
            Fonction__c = 'Particulier',
            ServiceDepartement__c = 'Commerce',
            TECH_SAP_Language__c = 'FR',
            SAP_ID__c = 'SAPCONTACTB2BNOROLE',
            Role__c = 'Payeur'
        );
        insert contactB2BWithoutRole;

        /*
         * Données B2C
         */
        Account accountB2C = new Account(
            Name = 'Agence Test B2C',
            Tech_SAP_Id__c = 'SAPB2C1234',
            Pays__c = 'FRANCE',
            RecordTypeId = accountB2CRtId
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
            MobilePhone = '063456884',
            Telephone_fixe__c = '0123456700',
            Email = 'b2c@test.test',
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
            SalesAreaData__c = sadB2C.Id,
            StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync,
            Contact_B2C__c = contactB2C.Id
        );
        insert oppyB2C;
    }

    @IsTest
    static void testB2BBehaviorWithRoleContact() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Contact contact = [
            SELECT Id,
                   FirstName,
                   LastName,
                   MobilePhone,
                   Phone,
                   Telephone_fixe__c,
                   Salutation,
                   Role__c,
                   classification_fiscale_client__c
            FROM Contact
            WHERE LastName = 'Contact B2B With Role'
            LIMIT 1
        ];

        contact.classification_fiscale_client__c = '2';
        update contact;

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

        System.debug('============== TEST B2B WITH ROLE interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé pour le contact B2B avec RoleContact.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_C'),
            'Le payload Contact B2B doit contenir Compte_C.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_S'),
            'Le payload Contact B2B doit contenir Compte_S, même vide.'
        );
    }

    @IsTest
    static void testB2BBehaviorWithoutRoleContact() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Contact contact = [
            SELECT Id,
                   FirstName,
                   LastName,
                   MobilePhone,
                   Phone,
                   Telephone_fixe__c,
                   Salutation,
                   Role__c,
                   classification_fiscale_client__c
            FROM Contact
            WHERE LastName = 'Contact B2B Without Role'
            LIMIT 1
        ];

        contact.classification_fiscale_client__c = '2';
        update contact;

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

        System.debug('============== TEST B2B WITHOUT ROLE interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé pour le contact B2B même sans RoleContact.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_C'),
            'Le payload Contact B2B sans RoleContact doit contenir Compte_C.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('Compte_S'),
            'Le payload Contact B2B sans RoleContact doit contenir Compte_S vide.'
        );
    }

    @IsTest
    static void testB2CBehavior() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Contact contact = [
            SELECT Id,
                   FirstName,
                   LastName,
                   MobilePhone,
                   Phone,
                   Telephone_fixe__c,
                   Salutation,
                   Role__c,
                   classification_fiscale_client__c
            FROM Contact
            WHERE LastName = 'Contact B2C'
            LIMIT 1
        ];

        contact.classification_fiscale_client__c = '2';
        update contact;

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
            'Un monitoring doit être créé pour le contact B2C.'
        );
    }
}