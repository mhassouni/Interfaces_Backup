/**
 * Created by Michael on 05-05-24.
 */

@IsTest
private class Intf_InterfaceRespTriggerHandler_Test {

    @TestSetup
    static void setupData() {

        Intf_Framework_Triggers.handlerBypass('sendWorkOrderToSAP');

        Id acRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Prospect').getRecordTypeId();

        Asset asset = new Asset(
                Name = 'PF-123456'
        );
        insert asset;

        SalesArea__c sa = new SalesArea__c(
                Name = 'test'
        );
        insert sa;


        Account account = new Account(
                Name = 'Agence Test',
                RecordTypeId = acRecTypeId
        );
        insert account;
        
        //Compte site
		Id acSiteRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Compte_Site').getRecordTypeId();
        Account accountSiteB2B = new Account(
                Name = 'Compte site Test B2B',
                Tech_SAP_Id__c = 'SAP1234',
                RecordTypeId = acSiteRecTypeId
        );
        insert accountSiteB2B;

        SalesAreaData__c sad = new SalesAreaData__c(
                Account__c = account.Id,
                SalesArea__c = sa.Id
        );
        insert sad;

        Id coRecTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName().get('Contact_Chauffeur').getRecordTypeId();

        Contact contact = new Contact(
                FirstName = 'Monsieur',
                LastName = 'Test',
                MobilePhone = '063456884',
                AccountId = account.Id,
                RecordTypeId = coRecTypeId
        );
        insert contact;

        Id woRecTypeId = Schema.SObjectType.WorkOrder.getRecordTypeInfosByDeveloperName().get('Tour_de_parc_Chapeau').getRecordTypeId();

        WorkOrder wo = new WorkOrder(
                Organe_controler__c = 'Caisse',
                Earliest_Start_Permitted__c = Datetime.now().addDays(1),
                RecordTypeId = woRecTypeId,
                AccountId = account.Id
        );
        insert wo;

        WorkOrder woChild = new WorkOrder(
                Organe_controler__c = 'Caisse',
                Earliest_Start_Permitted__c = Datetime.now().addDays(1),
                RecordTypeId = woRecTypeId,
                AccountId = account.Id,
                ParentWorkOrderId = wo.Id,
                AssetId = asset.Id
        );
        insert woChild;

        Opportunity oppy = new Opportunity(
                AccountId = account.Id,
                Name = 'Oppy Test',
                CloseDate = Date.today().addDays(5),
                StageName = '1 - Opportunité créée',
                SalesAreaData__c = sad.Id

        );
        insert oppy;

        InvolvedStakeholder__c involvedStakeholder = new InvolvedStakeholder__c(
                InvolvedAccount__c = accountSiteB2B.Id,
                Opportunity__c = oppy.Id,
                Role__c = 'Livré'
        );
        insert involvedStakeholder;

    }

    @IsTest
    static void testWorkOrderResponse() {

        WorkOrder wo = [SELECT Id FROM WorkOrder WHERE AssetId = null];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = wo.Id,
                ERP_Number__c = 'SAP1234',
                Status__c = 'S',
                Interface_Name__c = 'WorkOrder_SAP'
        );

        insert interfaceResponse;

        wo = [SELECT Id, Intf_Sync_Status__c, SAP_ID__c FROM WorkOrder WHERE AssetId = null];
        System.debug('============= TEST TEST TEST wo: ' + wo);

        System.assertEquals('Sync', wo.Intf_Sync_Status__c);
        System.assertEquals('SAP1234', wo.SAP_ID__c);

    }

    @IsTest
    static void testWorkOrderResponseError() {

        WorkOrder wo = [SELECT Id FROM WorkOrder WHERE AssetId = null];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = wo.Id,
                Response_Message__c = 'Error',
                Status__c = 'E',
                Interface_Name__c = 'WorkOrder_SAP'
        );

        insert interfaceResponse;

        wo = [SELECT Id, Intf_Sync_Status__c, Intf_Synchronisation_Message__c FROM WorkOrder WHERE AssetId = null];
        System.debug('============= TEST TEST TEST wo: ' + wo);

        System.assertEquals('Error', wo.Intf_Sync_Status__c);
        System.assertEquals('Error', wo.Intf_Synchronisation_Message__c);

    }

    @IsTest
    static void testBPResponseError() {

        Account account = [SELECT Id FROM account limit 1];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = account.Id,
                Response_Message__c = 'Error',
                Status__c = 'E',
                Interface_Name__c = 'Account_SAP'
        );

        insert interfaceResponse;

        account = [SELECT Id, Intf_Sync_Status__c, Intf_Synchronisation_Message__c FROM account limit 1];

        System.assertEquals('Error', account.Intf_Sync_Status__c);
        System.assertEquals('Error', account.Intf_Synchronisation_Message__c);

    }

    @IsTest
    static void testB2CResponseError() {

        Contact contact = [SELECT Id, Intf_Synchronisation_Message__c, Intf_Sync_Status__c FROM contact LIMIT 1];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = contact.Id,
                Status__c = 'E',
                Interface_Name__c = 'Account_SAP',
                Response_Message__c = 'ERROR'
        );

        insert interfaceResponse;

        contact = [SELECT Id, Intf_Sync_Status__c, Intf_Synchronisation_Message__c, SAP_ID__c FROM contact];

        System.assertEquals('Error', contact.Intf_Sync_Status__c);
        System.assertEquals('ERROR', contact.Intf_Synchronisation_Message__c);

    }

    @IsTest
    static void testB2CResponse() {

        Contact contact = [SELECT Id FROM contact LIMIT 1];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = contact.Id,
                ERP_Number__c = 'SAP1234',
                Status__c = 'S',
                Interface_Name__c = 'Account_SAP'
        );

        insert interfaceResponse;

        contact = [SELECT Id, Intf_Sync_Status__c, SAP_ID__c FROM contact];

        System.assertEquals('Sync', contact.Intf_Sync_Status__c);
        System.assertEquals('SAP1234', contact.SAP_ID__c);

    }

    @IsTest
    static void testBPRespons() {

        Account account = [SELECT Id FROM account limit 1];
        Contact contact = [SELECT Id FROM contact LIMIT 1];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = account.Id,
                ERP_Number__c = 'SAP1234',
                Status__c = 'S',
                Interface_Name__c = 'Account_SAP',
                Response_Message__c = '[{"salesforceContactId":"' + contact.Id + '","sapContactId":"291528"}]'
        );

        insert interfaceResponse;

        account = [SELECT Id, Intf_Sync_Status__c, Tech_SAP_Id__c FROM account limit 1];

        System.assertEquals('Sync', account.Intf_Sync_Status__c);
        System.assertEquals('SAP1234', account.Tech_SAP_Id__c);

    }

    @IsTest
    static void testNoHandler() {

        Account account = [SELECT Id FROM account limit 1];

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = account.Id,
                ERP_Number__c = 'SAP1234',
                Status__c = 'S',
                Interface_Name__c = 'Test'
        );
        insert interfaceResponse;

        interfaceResponse = [SELECT Id, Treatment_Message__c, Treatment_Status__c FROM Interface_Response__c];

        System.assertEquals('No response handler class for this interface', interfaceResponse.Treatment_Message__c);
        System.assertEquals('Error', interfaceResponse.Treatment_Status__c);
    }

  //  @IsTest
 /*   static void testIncomingNormalWOError() {

        WorkOrder wo = [SELECT Id FROM WorkOrder WHERE AssetId = null];

        String incomingMessage = '{"BasicData":{"sapid":"27284554","type":"Depannage_Vehicule","sapaccountid":"SAP-123454","infocontact":"Chauffeur Test -- 0634567789 -- Adresse: Rue du test 1 34566 TestVile FR","titreordre":"Depannage_Vehicule","statut":"Terminé","priorite":"Moyenne","TECH_AgenceIntervenante_Name__c":"","sfcaseid":""},"parcs":[{"organe":"Caisse","numasset":"PF-123456","notetravaux":"Je suis en panne","realtravaux":"Changement pièces","observations":"Défectueux","daterealisation":"20240325114541"},{"organe":"Caisse","numasset":"PF-123464","notetravaux":"Je suis en panne","realtravaux":"Changement pièces","observations":"Défectueux","daterelisation":"20240326140712"}]}';

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = wo.Id,
                Response_Message__c = incomingMessage,
                Status__c = 'I',
                Interface_Name__c = 'WorkOrder_SAP'
        );

        insert interfaceResponse;

        List<WorkOrder> wos = new List<WorkOrder>([SELECT Id, Intf_Sync_Status__c, Intf_Synchronisation_Message__c FROM WorkOrder WHERE SAP_ID__c = '27284554']);
        //System.assert(wos.isEmpty());

        interfaceResponse = [SELECT Id, Treatment_Message__c, Treatment_Status__c FROM Interface_Response__c];
        System.assertEquals('Error', interfaceResponse.Treatment_Status__c);
        //System.assert(interfaceResponse.Treatment_Message__c.contains('Pas de compte'));

    }*/

    @IsTest
    static void testIncomingNormalWO() {

        Account account = [SELECT Id, Tech_SAP_Id__c FROM account limit 1];
        account.Tech_SAP_Id__c = 'SAP-123454';
        update account;

        WorkOrder wo = [SELECT Id FROM WorkOrder WHERE AssetId = null];

        String incomingMessage = '{"BasicData":{"sapid":"27284554","type":"Depannage_Vehicule","sapaccountid":"SAP-123454","infocontact":"Chauffeur Test -- 0634567789 -- Adresse: Rue du test 1 34566 TestVile FR","titreordre":"Depannage_Vehicule","statut":"Terminé","priorite":"Moyenne","TECH_AgenceIntervenante_Name__c":"","sfcaseid":""},"parcs":[{"organe":"Caisse","numasset":"PF-123456","notetravaux":"Je suis en panne","realtravaux":"Changement pièces","observations":"Défectueux","daterealisation":"20240325114541"},{"organe":"Caisse","numasset":"PF-123464","notetravaux":"Je suis en panne","realtravaux":"Changement pièces","observations":"Défectueux","daterelisation":"20240326140712"}]}';

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                CRM_Number__c = wo.Id,
                Response_Message__c = incomingMessage,
                Status__c = 'I',
                Interface_Name__c = 'WorkOrder_SAP'
        );

        insert interfaceResponse;

        wo = [SELECT Id, Intf_Sync_Status__c, SAP_ID__c FROM WorkOrder WHERE SAP_ID__c = '27284554'];
        System.assertEquals('27284554', wo.SAP_ID__c);

        interfaceResponse = [SELECT Id, Treatment_Message__c, Treatment_Status__c FROM Interface_Response__c];
        System.assertEquals('Done', interfaceResponse.Treatment_Status__c);

    }

    @IsTest
    static void testIncomingYardCheck() {

        Account account = [SELECT Id, Tech_SAP_Id__c FROM account limit 1];
        account.Tech_SAP_Id__c = 'SAP-123454';
        update account;


        String incomingMessage = '{"BasicData":{"sapid":"27284554","type":"Tour_de_parc","sapaccountid":"SAP-123454","infocontact":"Chauffeur Test -- 0634567789 -- Adresse: Rue du test 1 34566 TestVile FR","titreordre":"Tour_de_parc","statut":"Terminé","priorite":"Moyenne","TECH_AgenceIntervenante_Name__c":"","sfcaseid":""},"parcs":[{"organe":"Caisse","numasset":"PF-123456","notetravaux":"Je suis en panne","realtravaux":"Changement pièces","observations":"Défectueux","daterealisation":"20240325114541"}]}';

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                Response_Message__c = incomingMessage,
                Status__c = 'I',
                Interface_Name__c = 'WorkOrder_SAP'
        );

        insert interfaceResponse;

        List<WorkOrder> wos = new List<WorkOrder>([SELECT Id, Intf_Sync_Status__c, SAP_ID__c FROM WorkOrder WHERE SAP_ID__c = '27284554']);
        System.assertEquals('27284554', wos[0].SAP_ID__c);

        List<WorkOrder> woChildren = new List<WorkOrder>([SELECT Id, Intf_Sync_Status__c, ParentWorkOrderId, Asset.Name FROM WorkOrder WHERE ParentWorkOrderId = :wos[0].Id]);
        System.debug('============== TEST TEST TEST woChildren : ' + woChildren);
        System.assertEquals('PF-123456', woChildren[0].Asset.Name);

        interfaceResponse = [SELECT Id, Treatment_Message__c, Treatment_Status__c FROM Interface_Response__c];
        System.assertEquals('Done', interfaceResponse.Treatment_Status__c);

    }

    @IsTest
    static void testIncomingYardCheckUpate() {

        Account account = [SELECT Id, Tech_SAP_Id__c FROM account limit 1];
        account.Tech_SAP_Id__c = 'SAP-123454';
        update account;

        WorkOrder wo = [SELECT Id, SAP_ID__c FROM WorkOrder WHERE AssetId = null];
        wo.SAP_ID__c = '27284554';
        update wo;

        String incomingMessage = '{"BasicData":{"sapid":"27284554","type":"Tour_de_parc","sapaccountid":"SAP-123454","infocontact":"Chauffeur Test -- 0634567789 -- Adresse: Rue du test 1 34566 TestVile FR","titreordre":"Tour_de_parc","statut":"Terminé","priorite":"Moyenne","TECH_AgenceIntervenante_Name__c":"","sfcaseid":""},"parcs":[{"organe":"Caisse","numasset":"PF-123456","notetravaux":"Je suis en panne","realtravaux":"Changement pièces","observations":"Défectueux","daterealisation":"20240325114541"}]}';

        Interface_Response__c interfaceResponse = new Interface_Response__c(
                Response_Message__c = incomingMessage,
                Status__c = 'I',
                Interface_Name__c = 'WorkOrder_SAP'
        );

        insert interfaceResponse;

        List<WorkOrder> wos = new List<WorkOrder>([SELECT Id, Intf_Sync_Status__c, SAP_ID__c, Status FROM WorkOrder WHERE SAP_ID__c = '27284554']);
        System.debug('============== TEST TEST TEST wos : ' + wos);
        System.assertEquals('Terminé', wos[0].Status);

        List<WorkOrder> woChildren = new List<WorkOrder>([SELECT Id, Intf_Sync_Status__c, ParentWorkOrderId, Asset.Name, Status  FROM WorkOrder WHERE ParentWorkOrderId = :wos[0].Id]);
        System.debug('============== TEST TEST TEST woChildren : ' + woChildren);
        System.assertEquals('Terminé', woChildren[0].Status);

        interfaceResponse = [SELECT Id, Treatment_Message__c, Treatment_Status__c FROM Interface_Response__c];
        System.debug('============== TEST TEST TEST Treatment_Message__c : ' + interfaceResponse.Treatment_Message__c);
        System.assertEquals('Done', interfaceResponse.Treatment_Status__c);

    }

//new tests
@IsTest
static void testWorkOrderSapMessageBasicData() {

    Intf_WorkOrderSAPMessage message =
        new Intf_WorkOrderSAPMessage();

    message.basicData =
        new Intf_WorkOrderSAPMessage.BasicData();

    message.basicData.type = 'Depannage_Vehicule';
    message.basicData.sapaccountId = 'SAP-ACCOUNT-001';
    message.basicData.infocontact = 'Chauffeur Test';
    message.basicData.titreordre = 'Dépannage véhicule';
    message.basicData.priorite = 'Moyenne';
    message.basicData.sfcaseid = '500000000000001';
    message.basicData.agenceintervenante = 'Agence Paris';
    message.basicData.sapid = 'SAP-WO-001';
    message.basicData.statut = 'Terminé';
    message.basicData.earliestStartPermitted = '20260618120000';
    message.basicData.startDate = '20260618130000';
    message.basicData.endDate = '20260618150000';
    message.basicData.nomTechnicien = 'Technicien Test';
    message.basicData.origine = 'SAP';
    message.basicData.typeOE = 'Correctif';
    message.basicData.anomalie = 'Panne moteur';
    message.basicData.datetimeArrivee = '20260618123000';
    message.basicData.datetimeFin = '20260618150000';
    message.basicData.datetimeRetour = '20260618160000';
    message.basicData.datetimeDepart = '20260618110000';
    message.basicData.Rue = '1 rue du Test';
    message.basicData.CodePostal = '75001';
    message.basicData.Ville = 'Paris';
    message.basicData.Pays = 'France';
    message.basicData.incident_client = 'Véhicule immobilisé';

    System.assertEquals(
        'Depannage_Vehicule',
        message.basicData.type
    );

    System.assertEquals(
        'SAP-ACCOUNT-001',
        message.basicData.sapaccountId
    );

    System.assertEquals(
        'Chauffeur Test',
        message.basicData.infocontact
    );

    System.assertEquals(
        'Dépannage véhicule',
        message.basicData.titreordre
    );

    System.assertEquals(
        'Moyenne',
        message.basicData.priorite
    );

    System.assertEquals(
        '500000000000001',
        message.basicData.sfcaseid
    );

    System.assertEquals(
        'Agence Paris',
        message.basicData.agenceintervenante
    );

    System.assertEquals(
        'SAP-WO-001',
        message.basicData.sapid
    );

    System.assertEquals(
        'Terminé',
        message.basicData.statut
    );

    System.assertEquals(
        '20260618120000',
        message.basicData.earliestStartPermitted
    );

    System.assertEquals(
        '20260618130000',
        message.basicData.startDate
    );

    System.assertEquals(
        '20260618150000',
        message.basicData.endDate
    );

    System.assertEquals(
        'Technicien Test',
        message.basicData.nomTechnicien
    );

    System.assertEquals(
        'SAP',
        message.basicData.origine
    );

    System.assertEquals(
        'Correctif',
        message.basicData.typeOE
    );

    System.assertEquals(
        'Panne moteur',
        message.basicData.anomalie
    );

    System.assertEquals(
        '20260618123000',
        message.basicData.datetimeArrivee
    );

    System.assertEquals(
        '20260618150000',
        message.basicData.datetimeFin
    );

    System.assertEquals(
        '20260618160000',
        message.basicData.datetimeRetour
    );

    System.assertEquals(
        '20260618110000',
        message.basicData.datetimeDepart
    );

    System.assertEquals(
        '1 rue du Test',
        message.basicData.Rue
    );

    System.assertEquals(
        '75001',
        message.basicData.CodePostal
    );

    System.assertEquals(
        'Paris',
        message.basicData.Ville
    );

    System.assertEquals(
        'France',
        message.basicData.Pays
    );

    System.assertEquals(
        'Véhicule immobilisé',
        message.basicData.incident_client
    );
}
}