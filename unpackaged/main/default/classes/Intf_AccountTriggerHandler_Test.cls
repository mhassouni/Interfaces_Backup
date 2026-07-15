@IsTest
private class Intf_AccountTriggerHandler_Test {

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

        Id contactB2BRtId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Contact_Commercial')
            .getRecordTypeId();

        /*
         * Compte B2B avec contact + RoleContact.
         * Objectif : couvrir le chemin complet Account update -> payload avec Contacts.
         */
        Account accountB2BWithContact = new Account(
            Name = 'Agence Test Account B2B With Contact',
            Tech_SAP_Id__c = 'SAP_ACCOUNT_001',
            Pays__c = 'FRANCE',
            DB_DUNS_Number__c = '111111111',
            RecordTypeId = accountProspectRtId,
            classification_fiscale_client__c = '1'
        );
        insert accountB2BWithContact;

        SalesAreaData__c sadB2BWithContact = new SalesAreaData__c(
            Account__c = accountB2BWithContact.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2BWithContact;

        Contact contactB2B = new Contact(
            FirstName = 'Monsieur',
            LastName = 'Account Contact B2B',
            MobilePhone = '0612345678',
            Telephone_fixe__c = '0123456789',
            Fax = '0123456799',
            Email = 'account.contact.b2b@test.test',
            AccountId = accountB2BWithContact.Id,
            RecordTypeId = contactB2BRtId,
            Fonction__c = 'Particulier',
            ServiceDepartement__c = 'Commerce',
            TECH_SAP_Language__c = 'FR',
            SAP_ID__c = 'SAP_CONTACT_001'
        );
        insert contactB2B;

        Opportunity oppyB2B = new Opportunity(
            AccountId = accountB2BWithContact.Id,
            Name = 'Oppy Account B2B Test',
            CloseDate = Date.today().addDays(5),
            SalesAreaData__c = sadB2BWithContact.Id,
            StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync
        );
        insert oppyB2B;

        RoleContact__c roleContactB2B = new RoleContact__c(
            Contact__c = contactB2B.Id,
            CompteOpportunite__c = accountB2BWithContact.Id,
            Opportunite__c = oppyB2B.Id,
            Role__c = 'Payeur'
        );
        insert roleContactB2B;

        /*
         * Compte B2B sans contact.
         * Objectif : couvrir le cas où contactsByAccountIds.get(account.Id) est null.
         */
        Account accountB2BWithoutContact = new Account(
            Name = 'Agence Test Account B2B Without Contact',
            Tech_SAP_Id__c = 'SAP_ACCOUNT_002',
            Pays__c = 'FRANCE',
            DB_DUNS_Number__c = '222222222',
            RecordTypeId = accountProspectRtId,
            classification_fiscale_client__c = '1'
        );
        insert accountB2BWithoutContact;

        SalesAreaData__c sadB2BWithoutContact = new SalesAreaData__c(
            Account__c = accountB2BWithoutContact.Id,
            SalesArea__c = sa.Id
        );
        insert sadB2BWithoutContact;

        /*
         * Compte sans SAP ID.
         * Objectif : vérifier qu'un changement surveillé ne déclenche pas si Tech_SAP_Id__c est vide.
         */
        Account accountB2BWithoutSapId = new Account(
            Name = 'Agence Test Account B2B Without SAP',
            Tech_SAP_Id__c = null,
            Pays__c = 'FRANCE',
            DB_DUNS_Number__c = '333333333',
            RecordTypeId = accountProspectRtId,
            classification_fiscale_client__c = '1'
        );
        insert accountB2BWithoutSapId;
    }

    @IsTest
    static void testB2BAccountUpdateWithContactAndRoleContact() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Account acc = [
            SELECT Id,
                   Name,
                   Tech_SAP_Id__c,
                   classification_fiscale_client__c
            FROM Account
            WHERE Name = 'Agence Test Account B2B With Contact'
            LIMIT 1
        ];

        acc.classification_fiscale_client__c = '2';
        update acc;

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

        System.debug('============== TEST ACCOUNT B2B WITH CONTACT interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé pour un Account B2B avec SAP ID et champ surveillé modifié.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('SAP_ACCOUNT_001'),
            'Le payload doit contenir le SAP ID du compte.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('SAP_CONTACT_001'),
            'Le payload doit contenir le SAP ID du contact.'
        );
    }

    @IsTest
    static void testB2BAccountUpdateWithoutContact() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Account acc = [
            SELECT Id,
                   Name,
                   Tech_SAP_Id__c,
                   classification_fiscale_client__c
            FROM Account
            WHERE Name = 'Agence Test Account B2B Without Contact'
            LIMIT 1
        ];

        acc.classification_fiscale_client__c = '2';
        update acc;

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

        System.debug('============== TEST ACCOUNT B2B WITHOUT CONTACT interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            1,
            interfaceMonitorings.size(),
            'Un monitoring doit être créé même si le compte B2B n’a pas de contact.'
        );

        System.assert(
            interfaceMonitorings[0].OutgoingMessage__c != null &&
            interfaceMonitorings[0].OutgoingMessage__c.contains('SAP_ACCOUNT_002'),
            'Le payload doit contenir le SAP ID du compte sans contact.'
        );
    }

    @IsTest
    static void testB2BAccountUpdateWithoutSapIdDoesNotTrigger() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Account acc = [
            SELECT Id,
                   Name,
                   Tech_SAP_Id__c,
                   classification_fiscale_client__c
            FROM Account
            WHERE Name = 'Agence Test Account B2B Without SAP'
            LIMIT 1
        ];

        acc.classification_fiscale_client__c = '2';
        update acc;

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

        System.debug('============== TEST ACCOUNT WITHOUT SAP interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            0,
            interfaceMonitorings.size(),
            'Aucun monitoring ne doit être créé si le compte n’a pas de Tech_SAP_Id__c.'
        );
    }

    @IsTest
    static void testB2BAccountUpdateNonMonitoredFieldDoesNotTrigger() {

        Test.startTest();

        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Account acc = [
            SELECT Id,
                   Name,
                   Tech_SAP_Id__c,
                   Description
            FROM Account
            WHERE Name = 'Agence Test Account B2B With Contact'
            LIMIT 1
        ];

        acc.Description = 'Changement non surveillé';
        update acc;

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

        System.debug('============== TEST ACCOUNT NON MONITORED FIELD interfaceMonitorings: ' + interfaceMonitorings);

        System.assertEquals(
            0,
            interfaceMonitorings.size(),
            'Aucun monitoring ne doit être créé si aucun champ surveillé n’est modifié.'
        );
    }
}