@IsTest
private class Intf_ContactTriggerHandler_Test {
    @TestSetup
    static void setupData() {

        SalesArea__c sa = new SalesArea__c(
            Name = 'test'
        );
        insert sa;

        Id acRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Prospect').getRecordTypeId();

        Account accountB2B = new Account(
                Name = 'Agence Test B2B',
                Tech_SAP_Id__c = 'SAP1234',
            	Pays__c='FRANCE',
                RecordTypeId = acRecTypeId
        );
        insert accountB2B;

        Account accountB2C = new Account(
                Name = 'Agence Test B2C',
                Tech_SAP_Id__c = 'SAP1234',
            	Pays__c='FRANCE',
                RecordTypeId = acRecTypeId
        );
        insert accountB2C;
//Compte site
Id acSiteRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Compte_Site').getRecordTypeId();

        Account accountSiteB2B = new Account(
                Name = 'Compte site Test B2B',
                Tech_SAP_Id__c = 'SAP1234',Pays__c='FRANCE',PaysExploitation__c='FRANCE',
                RecordTypeId = acSiteRecTypeId
        );
        insert accountSiteB2B;
        
        
        SalesAreaData__c sadB2C = new SalesAreaData__c(
                Account__c = accountB2C.Id,
                SalesArea__c = sa.Id
        );
        insert sadB2C;

        SalesAreaData__c sadB2B = new SalesAreaData__c(
                Account__c = accountB2B.Id,
                SalesArea__c = sa.Id
        );
        insert sadB2B;

        Id coRecTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Particulier_B2C').getRecordTypeId();
        Id coRecTypeClientId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Contact_Commercial').getRecordTypeId();

        Contact contactB2B = new Contact(
                FirstName = 'Monsieur',
                LastName = 'contactB2B',
                MobilePhone = '0612345678',
                Email = 'test@test.test',
                AccountId = accountB2B.Id,
                RecordTypeId = coRecTypeClientId,
                Fonction__c = 'Particulier',
                SAP_ID__c = '1234'
        );
        insert contactB2B;

        Contact contactB2C = new Contact(
                FirstName = 'Monsieur',
                LastName = 'contactB2C',
                MobilePhone = '063456884',
                AccountId = accountB2C.Id,
                RecordTypeId = coRecTypeId,
                Fonction__c = 'Particulier',
            	PaysFacturation__c='FRANCE',
                SAP_ID__c = '1234567'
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

        Opportunity oppyB2B = new Opportunity(
                AccountId = accountB2B.Id,
                Name = 'Oppy B2B Test',
                CloseDate = Date.today().addDays(5),
                SalesAreaData__c = sadB2B.Id,
                StageName = System.Label.Intf_Default_Oppy_BP_Status_Sync
        );
        insert oppyB2B;

        InvolvedStakeholder__c involvedStakeholderB2B = new InvolvedStakeholder__c(
                InvolvedAccount__c = accountSiteB2B.Id,
                Opportunity__c = oppyB2B.Id,
                Role__c = 'Livré'
        );
        insert involvedStakeholderB2B;

        RoleContact__c roleContactB2B = new RoleContact__c(
                Contact__c = contactB2B.Id,
                CompteOpportunite__c = accountB2B.Id,
                Opportunite__c = oppyB2B.Id,
                Role__c = 'Payeur'

        );
        insert roleContactB2B;

    }

    @IsTest
    static void testB2BBehavior() {

        Test.startTest();
        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        Contact contact = [SELECT Id,  FirstName, LastName, MobilePhone, Phone, Salutation, Role__c FROM Contact WHERE LastName = 'contactB2B'];
        
        contact.classification_fiscale_client__c = '2';
		 
        update contact;

        Test.stopTest();

        List<Interface_monitoring__c> interfaceMonitorings = new List<Interface_monitoring__c>([SELECT Id, Status__c, Status_Code__c, OutgoingMessage__c, ResponseMessage__c, CreatedDate FROM Interface_monitoring__c]);
        System.debug('============== TEST TEST TEST interfaceMonitorings: ' + interfaceMonitorings);
        System.assertEquals(1, interfaceMonitorings.size());
    }

    @IsTest
    static void testB2CBehavior() {

        Test.startTest();
        Contact contact = [SELECT Id,  FirstName, LastName, MobilePhone, Phone, Salutation, Role__c FROM Contact WHERE LastName = 'contactB2C'];
        Intf_WebserviceMock.status = 200;
        Test.setMock(HttpCalloutMock.class, new Intf_WebserviceMock());

        contact.classification_fiscale_client__c = '2';

        update contact;

        Test.stopTest();

        List<Interface_monitoring__c> interfaceMonitorings = new List<Interface_monitoring__c>([SELECT Id, Status__c, Status_Code__c, OutgoingMessage__c, ResponseMessage__c, CreatedDate FROM Interface_monitoring__c]);
        System.debug('============== TEST TEST TEST interfaceMonitorings: ' + interfaceMonitorings);
        System.assertEquals(1, interfaceMonitorings.size());
    }
}