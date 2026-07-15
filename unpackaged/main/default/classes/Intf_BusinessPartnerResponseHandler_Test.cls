@IsTest
private class Intf_BusinessPartnerResponseHandler_Test {

    @TestSetup
    static void setupData() {
        Id prospectRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Prospect')
            .getRecordTypeId();

        Id compteSiteRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Compte_Site')
            .getRecordTypeId();

        Id contactRtId = Schema.SObjectType.Contact
            .getRecordTypeInfosByDeveloperName()
            .get('Contact_Commercial')
            .getRecordTypeId();

        Account compteC = new Account(
            Name = 'BPRH Compte C',
            RecordTypeId = prospectRtId,
            DB_DUNS_Number__c = '999999999',
            Tech_SAP_Id__c = null,
            Pays__c = 'FRANCE'
        );
        insert compteC;

        Account compteSExplicit = new Account(
            Name = 'BPRH Compte S Explicit',
            RecordTypeId = compteSiteRtId,
            ParentId = compteC.Id,
            DUNS_SITE__c = '111111111',
            Tech_SAP_Id__c = null,
            Pays__c = 'FRANCE'
        );
        insert compteSExplicit;

        Account compteSSameDuns = new Account(
            Name = 'BPRH Compte S Same DUNS',
            RecordTypeId = compteSiteRtId,
            ParentId = compteC.Id,
            DUNS_SITE__c = '999999999',
            Tech_SAP_Id__c = null,
            Pays__c = 'FRANCE'
        );
        insert compteSSameDuns;

        Contact contactSuccess = new Contact(
            FirstName = 'Contact',
            LastName = 'BPRH Success',
            AccountId = compteC.Id,
            RecordTypeId = contactRtId,
            Email = 'bprh.success@test.test',
            MobilePhone = '0600000001',
            Telephone_fixe__c = '0100000001'
        );
        insert contactSuccess;

        Contact contactError = new Contact(
            FirstName = 'Contact',
            LastName = 'BPRH Error',
            AccountId = compteC.Id,
            RecordTypeId = contactRtId,
            Email = 'bprh.error@test.test',
            MobilePhone = '0600000002',
            Telephone_fixe__c = '0100000002'
        );
        insert contactError;

        Contact contactDirect = new Contact(
            FirstName = 'Contact',
            LastName = 'BPRH Direct',
            AccountId = compteC.Id,
            RecordTypeId = contactRtId,
            Email = 'bprh.direct@test.test',
            MobilePhone = '0600000003',
            Telephone_fixe__c = '0100000003'
        );
        insert contactDirect;
    }

    @IsTest
    static void testSuccessAccountWithDetailedResultsAndSameDunsCompteS() {
        Account compteC = [
            SELECT Id, Tech_SAP_Id__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Name = 'BPRH Compte C'
            LIMIT 1
        ];

        Account compteSExplicit = [
            SELECT Id, Tech_SAP_Id__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Name = 'BPRH Compte S Explicit'
            LIMIT 1
        ];

        Account compteSSameDuns = [
            SELECT Id, Tech_SAP_Id__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Name = 'BPRH Compte S Same DUNS'
            LIMIT 1
        ];

        Contact contactSuccess = [
            SELECT Id, SAP_ID__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Contact
            WHERE LastName = 'BPRH Success'
            LIMIT 1
        ];

        Interface_Response__c response = new Interface_Response__c(
            CRM_Number__c = String.valueOf(compteC.Id),
            ERP_Number__c = 'SAP-COMPTE-C',
            Status__c = 'S',
            Response_Message__c =
                '[' +
                    '{"salesforceContactId":"' + contactSuccess.Id + '","sapContactId":"SAP-CONTACT-1"},' +
                    '{"salesforceCompteSId":"' + compteSExplicit.Id + '","sapCompteSId":"SAP-COMPTE-S-1"}' +
                ']'
        );
        insert response;

        Test.startTest();
        new Intf_BusinessPartnerResponseHandler().handleResponses(
            new List<Interface_Response__c>{ response }
        );
        Test.stopTest();

        compteC = [
            SELECT Tech_SAP_Id__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Id = :compteC.Id
        ];

        compteSExplicit = [
            SELECT Tech_SAP_Id__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Id = :compteSExplicit.Id
        ];

        compteSSameDuns = [
            SELECT Tech_SAP_Id__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Id = :compteSSameDuns.Id
        ];

        contactSuccess = [
            SELECT SAP_ID__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Contact
            WHERE Id = :contactSuccess.Id
        ];

        response = [
            SELECT Treatment_Status__c, Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals('SAP-COMPTE-C', compteC.Tech_SAP_Id__c);
        System.assertEquals('Sync', compteC.Intf_Sync_Status__c);
        System.assertEquals(null, compteC.Intf_Synchronisation_Message__c);

        System.assertEquals('SAP-COMPTE-S-1', compteSExplicit.Tech_SAP_Id__c);
        System.assertEquals('Sync', compteSExplicit.Intf_Sync_Status__c);
        System.assertEquals(null, compteSExplicit.Intf_Synchronisation_Message__c);

        System.assertEquals(
            'SAP-COMPTE-C',
            compteSSameDuns.Tech_SAP_Id__c,
            'Le Compte_S même DUNS doit récupérer le SAP ID du Compte_C.'
        );
        System.assertEquals('Sync', compteSSameDuns.Intf_Sync_Status__c);

        System.assertEquals('SAP-CONTACT-1', contactSuccess.SAP_ID__c);
        System.assertEquals('Sync', contactSuccess.Intf_Sync_Status__c);
        System.assertEquals(null, contactSuccess.Intf_Synchronisation_Message__c);

        System.assertEquals('Done', response.Treatment_Status__c);
    }

    @IsTest
    static void testErrorAccountWithDetailedResults() {
        Account compteC = [
            SELECT Id
            FROM Account
            WHERE Name = 'BPRH Compte C'
            LIMIT 1
        ];

        Account compteSExplicit = [
            SELECT Id
            FROM Account
            WHERE Name = 'BPRH Compte S Explicit'
            LIMIT 1
        ];

        Contact contactError = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'BPRH Error'
            LIMIT 1
        ];

        Interface_Response__c response = new Interface_Response__c(
            CRM_Number__c = String.valueOf(compteC.Id),
            Status__c = 'E',
            Response_Message__c =
                'Erreur Compte C principale' +
                '\n[' +
                    '{"salesforceContactId":"' + contactError.Id + '","errorMessage":"Erreur contact"},' +
                    '{"salesforceCompteSId":"' + compteSExplicit.Id + '","errorMessage":"Erreur site"}' +
                ']'
        );
        insert response;

        Test.startTest();
        new Intf_BusinessPartnerResponseHandler().handleResponses(
            new List<Interface_Response__c>{ response }
        );
        Test.stopTest();

        compteC = [
            SELECT Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Id = :compteC.Id
        ];

        compteSExplicit = [
            SELECT Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Account
            WHERE Id = :compteSExplicit.Id
        ];

        contactError = [
            SELECT Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Contact
            WHERE Id = :contactError.Id
        ];

        response = [
            SELECT Treatment_Status__c, Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals('Error', compteC.Intf_Sync_Status__c);
        System.assertEquals('Erreur Compte C principale', compteC.Intf_Synchronisation_Message__c);

        System.assertEquals('Error', compteSExplicit.Intf_Sync_Status__c);
        System.assertEquals('Erreur site', compteSExplicit.Intf_Synchronisation_Message__c);

        System.assertEquals('Error', contactError.Intf_Sync_Status__c);
        System.assertEquals('Erreur contact', contactError.Intf_Synchronisation_Message__c);

        System.assertEquals('Done', response.Treatment_Status__c);
    }

    @IsTest
    static void testDirectContactSuccessResponse() {
        Contact contactDirect = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'BPRH Direct'
            LIMIT 1
        ];

        Interface_Response__c response = new Interface_Response__c(
            CRM_Number__c = String.valueOf(contactDirect.Id),
            ERP_Number__c = 'SAP-CONTACT-DIRECT',
            Status__c = 'S',
            Response_Message__c = null
        );
        insert response;

        Test.startTest();
        new Intf_BusinessPartnerResponseHandler().handleResponses(
            new List<Interface_Response__c>{ response }
        );
        Test.stopTest();

        contactDirect = [
            SELECT SAP_ID__c, Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Contact
            WHERE Id = :contactDirect.Id
        ];

        response = [
            SELECT Treatment_Status__c, Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals('SAP-CONTACT-DIRECT', contactDirect.SAP_ID__c);
        System.assertEquals('Sync', contactDirect.Intf_Sync_Status__c);
        System.assertEquals(null, contactDirect.Intf_Synchronisation_Message__c);
        System.assertEquals('Done', response.Treatment_Status__c);
    }

    @IsTest
    static void testDirectContactErrorResponse() {
        Contact contactDirect = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'BPRH Direct'
            LIMIT 1
        ];

        Interface_Response__c response = new Interface_Response__c(
            CRM_Number__c = String.valueOf(contactDirect.Id),
            Status__c = 'E',
            Response_Message__c = 'Erreur directe contact'
        );
        insert response;

        Test.startTest();
        new Intf_BusinessPartnerResponseHandler().handleResponses(
            new List<Interface_Response__c>{ response }
        );
        Test.stopTest();

        contactDirect = [
            SELECT Intf_Sync_Status__c, Intf_Synchronisation_Message__c
            FROM Contact
            WHERE Id = :contactDirect.Id
        ];

        response = [
            SELECT Treatment_Status__c, Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals('Error', contactDirect.Intf_Sync_Status__c);
        System.assertEquals('Erreur directe contact', contactDirect.Intf_Synchronisation_Message__c);
        System.assertEquals('Done', response.Treatment_Status__c);
    }

    @IsTest
    static void testUnknownResponseStatus() {
        Account compteC = [
            SELECT Id
            FROM Account
            WHERE Name = 'BPRH Compte C'
            LIMIT 1
        ];

        Interface_Response__c response = new Interface_Response__c(
            CRM_Number__c = String.valueOf(compteC.Id),
            Status__c = 'X',
            Response_Message__c = 'Status inconnu'
        );
        insert response;

        Test.startTest();
        new Intf_BusinessPartnerResponseHandler().handleResponses(
            new List<Interface_Response__c>{ response }
        );
        Test.stopTest();

        response = [
            SELECT Treatment_Status__c, Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals('Error', response.Treatment_Status__c);
        System.assertEquals('Unknown status code', response.Treatment_Message__c);
    }

    @IsTest
    static void testInvalidCrmNumberIsHandledAsTreatmentError() {
        Interface_Response__c response = new Interface_Response__c(
            CRM_Number__c = 'INVALID_ID',
            Status__c = 'S',
            Response_Message__c = 'Invalid CRM Number'
        );
        insert response;

        Test.startTest();
        new Intf_BusinessPartnerResponseHandler().handleResponses(
            new List<Interface_Response__c>{ response }
        );
        Test.stopTest();

        response = [
            SELECT Treatment_Status__c, Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals('Error', response.Treatment_Status__c);
        System.assertNotEquals(null, response.Treatment_Message__c);
    }
}