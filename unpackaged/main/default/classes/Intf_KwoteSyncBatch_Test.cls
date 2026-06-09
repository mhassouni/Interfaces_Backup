/**
 * Created by Michael on 04-04-24.
 */

@IsTest
private class Intf_KwoteSyncBatch_Test {

    @TestSetup
    static void setupData() {

        SalesArea__c sa = new SalesArea__c(
                Name = 'test'
        );
        insert sa;

        Id acRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Prospect').getRecordTypeId();

        Account account = new Account(
                Name = 'Agence Test',
                Tech_SAP_Id__c = 'SAP1234',
                RecordTypeId = acRecTypeId,
                DB_Valeur_ID_Prefere__c = 'BE0547562822'
        );
        insert account;

        SalesAreaData__c sad = new SalesAreaData__c(
                Account__c = account.Id,
                SalesArea__c = sa.Id,
                PFRegion__c = 'PIBE'
        );
        insert sad;

    }

    @IsTest
    static void testBatchBehavior() {

        Intf_WebserviceMock.status = 200;
        Intf_WebserviceMock.interfaceToTest = 'KWOTE';

        Test.startTest();
        Test.setMock(HttpCalloutMock.class,new Intf_WebserviceMock());

        Intf_KwoteSyncBatch batch = new Intf_KwoteSyncBatch();
        Database.executeBatch(batch,200);

        Test.stopTest();

        SalesAreaData__c sad = [SELECT Id, Encours__c, LatePayment__c, Score__c FROM SalesAreaData__c LIMIT 1];
        System.debug('========================== TEST Intf_WebserviceCalloutKwote_Test sad: ' + sad);
        //System.assertEquals(1, sad.Encours__c);
        //System.assertEquals(1, sad.LatePayment__c);

    }

   
}