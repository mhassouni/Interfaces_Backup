@IsTest
private class Intf_WorkOrderResponseHandlerTest {

    private static final String CUSTOMER_SAP_ID = 'SAP-CUSTOMER-001';
    private static final String ASSET_NAME_1 = 'ASSET-TDP-001';
    private static final String ASSET_NAME_2 = 'ASSET-TDP-002';

    private static final String TDP_SAP_ID = 'SAP-TDP-001';

    /*
     * Les Record Types utilisés par la classe testée doivent exister dans l’org :
     * - Tour_de_parc
     * - Tour_de_parc_Lecture_Seule
     * - Tour_de_parc_Chapeau
     */

    @TestSetup
    static void setupData() {

        Account customerAccount = new Account(
            Name = 'Compte client test TDP',
            Tech_SAP_Id__c = CUSTOMER_SAP_ID
        );
        insert customerAccount;

        List<Asset> assets = new List<Asset>{
            new Asset(
                Name = ASSET_NAME_1,
                AccountId = customerAccount.Id,
                IsFromSAP__c=true
            ),
            new Asset(
                Name = ASSET_NAME_2,
                AccountId = customerAccount.Id,
                Date_du_dernier_tour_de_parc__c = Date.newInstance(2026, 1, 1),
                IsFromSAP__c=true
            )
        };

        insert assets;
    }

    /**
     * Vérifie le traitement d'une réponse SAP avec le statut S.
     */
    @IsTest
    static void testSuccessResponse() {

        WorkOrder wo = new WorkOrder(
            Subject = 'Work Order succès',
            Status = getValidWorkOrderStatus(),
            Intf_Sync_Status__c = 'InProgress'
        );
        insert wo;

        Interface_Response__c response = createInterfaceResponse(
            'S',
            String.valueOf(wo.Id),
            'SAP-WO-SUCCESS',
            null,
            null
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        WorkOrder updatedWO = [
            SELECT
                Id,
                SAP_ID__c,
                Intf_Sync_Status__c,
                Intf_Synchronisation_Message__c
            FROM WorkOrder
            WHERE Id = :wo.Id
        ];

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'SAP-WO-SUCCESS',
            updatedWO.SAP_ID__c,
            'Le SAP ID doit être renseigné sur le Work Order.'
        );

        System.assertEquals(
            'Sync',
            updatedWO.Intf_Sync_Status__c,
            'Le Work Order doit être marqué comme synchronisé.'
        );

        System.assertEquals(
            null,
            updatedWO.Intf_Synchronisation_Message__c,
            'Le message d’erreur précédent doit être supprimé.'
        );

        System.assertEquals(
            'Done',
            updatedResponse.Treatment_Status__c,
            'La réponse doit être marquée comme traitée.'
        );
    }

    /**
     * Vérifie le traitement d'une réponse SAP avec le statut E.
     */
    @IsTest
    static void testErrorResponse() {

        WorkOrder wo = new WorkOrder(
            Subject = 'Work Order erreur',
            Status = getValidWorkOrderStatus(),
            Intf_Sync_Status__c = 'InProgress'
        );
        insert wo;

        String sapErrorMessage = 'Erreur fonctionnelle retournée par SAP';

        Interface_Response__c response = createInterfaceResponse(
            'E',
            String.valueOf(wo.Id),
            null,
            sapErrorMessage,
            null
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        WorkOrder updatedWO = [
            SELECT
                Intf_Sync_Status__c,
                Intf_Synchronisation_Message__c
            FROM WorkOrder
            WHERE Id = :wo.Id
        ];

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Error',
            updatedWO.Intf_Sync_Status__c
        );

        System.assertEquals(
            sapErrorMessage,
            updatedWO.Intf_Synchronisation_Message__c
        );

        System.assertEquals(
            'Done',
            updatedResponse.Treatment_Status__c
        );
    }

    /**
     * Vérifie le traitement d'un code de statut inconnu.
     */
    @IsTest
    static void testUnknownStatus() {

        Interface_Response__c response = createInterfaceResponse(
            'X',
            null,
            null,
            null,
            null
        );

        Test.startTest();
       processResponse(response.Id);
        Test.stopTest();

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Error',
            updatedResponse.Treatment_Status__c
        );

        System.assertEquals(
            'Unknown status code',
            updatedResponse.Treatment_Message__c
        );
    }

    /**
     * Vérifie la création d'un Tour de parc :
     * - création du Work Order chapeau ;
     * - création des Work Orders enfants ;
     * - rattachement aux Assets ;
     * - récupération des champs enrichis ;
     * - mise à jour de la date du dernier TDP des Assets.
     */
    @IsTest
    static void testCreateTourDeParc() {

        String payload = buildTourDeParcPayload(
            TDP_SAP_ID,
            'Terminé',
            new List<Map<String, Object>>{
                buildParc(
                    ASSET_NAME_1,
                    '20260610103000',
                    'Observation asset 1',
                    125000
                ),
                buildParc(
                    ASSET_NAME_2,
                    '20260611114530',
                    'Observation asset 2',
                    82000
                )
            }
        );

        Interface_Response__c response = createInterfaceResponse(
            'I',
            null,
            null,
            null,
            payload
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        Id parentRecordTypeId = getRecordTypeId(
            WorkOrder.SObjectType,
            'Tour_de_parc_Chapeau'
        );

        Id childRecordTypeId = getRecordTypeId(
            WorkOrder.SObjectType,
            'Tour_de_parc_Lecture_Seule'
        );

        WorkOrder parentWO = [
            SELECT
                Id,
                AccountId,
                Status,
                RecordTypeId,
                SAP_ID__c,
                Intf_Sync_Status__c,
                Date_de_realisation__c
            FROM WorkOrder
            WHERE SAP_ID__c = :TDP_SAP_ID
            AND RecordTypeId = :parentRecordTypeId
            LIMIT 1
        ];

        System.assertEquals(
            'Terminé',
            parentWO.Status
        );

        System.assertEquals(
            'Sync',
            parentWO.Intf_Sync_Status__c
        );

        System.assertEquals(
            Datetime.newInstance(2026, 6, 11, 11, 45, 30),
            parentWO.Date_de_realisation__c,
            'Le parent doit reprendre la date la plus récente des enfants.'
        );

        List<WorkOrder> children = [
            SELECT
                Id,
                ParentWorkOrderId,
                AssetId,
                Asset.Name,
                Status,
                RecordTypeId,
                TECH_MERGE_Observations__c,
                Date_de_realisation__c,
                Km_constat__c
            FROM WorkOrder
            WHERE ParentWorkOrderId = :parentWO.Id
            ORDER BY Asset.Name
        ];

        System.assertEquals(
            2,
            children.size(),
            'Deux Work Orders enfants doivent être créés.'
        );

        for (WorkOrder child : children) {

            System.assertEquals(
                childRecordTypeId,
                child.RecordTypeId
            );

            System.assertEquals(
                parentWO.Id,
                child.ParentWorkOrderId
            );

            System.assertEquals(
                'Terminé',
                child.Status
            );

            if (child.Asset.Name == ASSET_NAME_1) {

                System.assertEquals(
                    'Observation asset 1',
                    child.TECH_MERGE_Observations__c
                );

                System.assertEquals(
                    Datetime.newInstance(2026, 6, 10, 10, 30, 0),
                    child.Date_de_realisation__c
                );

                System.assertEquals(
                    Decimal.valueOf('125000'),
                    child.Km_constat__c,
                    'Le kilométrage JSON doit être converti vers le type numérique du champ.'
                );

            } else if (child.Asset.Name == ASSET_NAME_2) {

                System.assertEquals(
                    'Observation asset 2',
                    child.TECH_MERGE_Observations__c
                );

                System.assertEquals(
                    Datetime.newInstance(2026, 6, 11, 11, 45, 30),
                    child.Date_de_realisation__c
                );

                System.assertEquals(
                    Decimal.valueOf('82000'),
                    child.Km_constat__c
                );
            }
        }

        Map<String, Asset> assetsByName = new Map<String, Asset>();

        for (Asset asset : [
            SELECT
                Name,
                Date_du_dernier_tour_de_parc__c
            FROM Asset
            WHERE Name IN :new Set<String>{
                ASSET_NAME_1,
                ASSET_NAME_2
            }
        ]) {
            assetsByName.put(asset.Name, asset);
        }

        System.assertEquals(
            Date.newInstance(2026, 6, 10),
            assetsByName.get(ASSET_NAME_1)
                .Date_du_dernier_tour_de_parc__c
        );

        System.assertEquals(
            Date.newInstance(2026, 6, 11),
            assetsByName.get(ASSET_NAME_2)
                .Date_du_dernier_tour_de_parc__c
        );

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Done',
            updatedResponse.Treatment_Status__c
        );
    }

    /**
     * Vérifie la mise à jour d'un Tour de parc existant.
     */
      @IsTest
   static void testUpdateExistingTourDeParc() {

        createExistingTourDeParc();

        String updatePayload = buildTourDeParcPayload(
            TDP_SAP_ID,
            'Terminé',
            new List<Map<String, Object>>{
                buildParc(
                    ASSET_NAME_1,
                    '20260715120000',
                    'Observation mise à jour asset 1',
                    130500
                ),
                buildParc(
                    ASSET_NAME_2,
                    '20260716131500',
                    'Observation mise à jour asset 2',
                    90000
                )
            }
        );

        Interface_Response__c response = createInterfaceResponse(
            'I',
            null,
            null,
            null,
            updatePayload
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        Id parentRecordTypeId = getRecordTypeId(
            WorkOrder.SObjectType,
            'Tour_de_parc_Chapeau'
        );

        WorkOrder parentWO = [
            SELECT
                Id,
                Status,
                Date_de_realisation__c
            FROM WorkOrder
            WHERE SAP_ID__c = :TDP_SAP_ID
            AND RecordTypeId = :parentRecordTypeId
            LIMIT 1
        ];

        System.assertEquals(
            'Terminé',
            parentWO.Status
        );

        System.assertEquals(
            Datetime.newInstance(2026, 7, 16, 13, 15, 0),
            parentWO.Date_de_realisation__c
        );

        Map<String, WorkOrder> childrenByAssetName =
            new Map<String, WorkOrder>();

        for (WorkOrder child : [
            SELECT
                Id,
                Asset.Name,
                Status,
                TECH_MERGE_Observations__c,
                Date_de_realisation__c,
                Km_constat__c
            FROM WorkOrder
            WHERE ParentWorkOrderId = :parentWO.Id
        ]) {
            childrenByAssetName.put(child.Asset.Name, child);
        }

        WorkOrder firstChild =
            childrenByAssetName.get(ASSET_NAME_1);

        System.assertEquals(
            'Observation mise à jour asset 1',
            firstChild.TECH_MERGE_Observations__c
        );

        System.assertEquals(
            Datetime.newInstance(2026, 7, 15, 12, 0, 0),
            firstChild.Date_de_realisation__c
        );

        System.assertEquals(
            Decimal.valueOf('130500'),
            firstChild.Km_constat__c
        );

        WorkOrder secondChild =
            childrenByAssetName.get(ASSET_NAME_2);

        System.assertEquals(
            'Observation mise à jour asset 2',
            secondChild.TECH_MERGE_Observations__c
        );

        System.assertEquals(
            Datetime.newInstance(2026, 7, 16, 13, 15, 0),
            secondChild.Date_de_realisation__c
        );

        Map<String, Asset> assetsByName = new Map<String, Asset>();

        for (Asset asset : [
            SELECT
                Name,
                Date_du_dernier_tour_de_parc__c
            FROM Asset
            WHERE Name IN :new Set<String>{
                ASSET_NAME_1,
                ASSET_NAME_2
            }
        ]) {
            assetsByName.put(asset.Name, asset);
        }

        System.assertEquals(
            Date.newInstance(2026, 7, 15),
            assetsByName.get(ASSET_NAME_1)
                .Date_du_dernier_tour_de_parc__c
        );

        System.assertEquals(
            Date.newInstance(2026, 7, 16),
            assetsByName.get(ASSET_NAME_2)
                .Date_du_dernier_tour_de_parc__c
        );

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Done',
            updatedResponse.Treatment_Status__c
        );
    }  

    /**
     * Vérifie qu'une date invalide est correctement remontée dans la réponse.
     */
    @IsTest
    static void testInvalidDate() {

        String payload = buildTourDeParcPayload(
            'SAP-TDP-INVALID-DATE',
            'Terminé',
            new List<Map<String, Object>>{
                buildParc(
                    ASSET_NAME_1,
                    'DATE_INVALIDE',
                    'Date incorrecte',
                    1000
                )
            }
        );

        Interface_Response__c response = createInterfaceResponse(
            'I',
            null,
            null,
            null,
            payload
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Error',
            updatedResponse.Treatment_Status__c
        );

        System.assert(
            updatedResponse.Treatment_Message__c != null &&
            updatedResponse.Treatment_Message__c.contains(
                'Error invalid date received'
            ),
            'Le message doit indiquer que la date reçue est invalide.'
        );
    }

    /**
     * Vérifie le comportement lorsqu'aucun SAP ID n'est fourni.
     */
    @IsTest
    static void testMissingSapId() {

        String payload = buildTourDeParcPayload(
            null,
            'Terminé',
            new List<Map<String, Object>>{
                buildParc(
                    ASSET_NAME_1,
                    '20260610103000',
                    'SAP ID absent',
                    1000
                )
            }
        );

        Interface_Response__c response = createInterfaceResponse(
            'I',
            null,
            null,
            null,
            payload
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Error',
            updatedResponse.Treatment_Status__c
        );

        System.assert(
            updatedResponse.Treatment_Message__c != null &&
            updatedResponse.Treatment_Message__c.contains(
                'Pas de SAP Id'
            )
        );
    }

    /**
     * Vérifie qu'un JSON invalide est transformé en erreur de traitement.
     */
    @IsTest
    static void testInvalidJson() {

        Interface_Response__c response = createInterfaceResponse(
            'I',
            null,
            null,
            null,
            '{"basicData": INVALID JSON}'
        );

        Test.startTest();
        processResponse(response.Id);
        Test.stopTest();

        Interface_Response__c updatedResponse = [
            SELECT
                Treatment_Status__c,
                Treatment_Message__c
            FROM Interface_Response__c
            WHERE Id = :response.Id
        ];

        System.assertEquals(
            'Error',
            updatedResponse.Treatment_Status__c
        );

        System.assertNotEquals(
            null,
            updatedResponse.Treatment_Message__c
        );
    }

    /*
     * Création d'un Tour de parc existant afin de couvrir
     * la branche de mise à jour.
     */
    private static void createExistingTourDeParc() {

        Account customer = [
            SELECT Id
            FROM Account
            WHERE Tech_SAP_Id__c = :CUSTOMER_SAP_ID
            LIMIT 1
        ];

        Map<String, Asset> assetsByName = new Map<String, Asset>();

        for (Asset asset : [
            SELECT Id, Name
            FROM Asset
            WHERE Name IN :new Set<String>{
                ASSET_NAME_1,
                ASSET_NAME_2
            }
        ]) {
            assetsByName.put(asset.Name, asset);
        }

        Id parentRecordTypeId = getRecordTypeId(
            WorkOrder.SObjectType,
            'Tour_de_parc_Chapeau'
        );

        Id childRecordTypeId = getRecordTypeId(
            WorkOrder.SObjectType,
            'Tour_de_parc_Lecture_Seule'
        );

        WorkOrder parentWO = new WorkOrder(
            Subject = 'Tour de parc existant',
            Status = getValidWorkOrderStatus(),
            RecordTypeId = parentRecordTypeId,
            AccountId = customer.Id,
            SAP_ID__c = TDP_SAP_ID,
            Intf_Sync_Status__c = 'Sync'
        );
        insert parentWO;

        List<WorkOrder> children = new List<WorkOrder>{
            new WorkOrder(
                Subject = 'TDP existant asset 1',
                Status = getValidWorkOrderStatus(),
                RecordTypeId = childRecordTypeId,
                AccountId = customer.Id,
                ParentWorkOrderId = parentWO.Id,
                AssetId = assetsByName.get(ASSET_NAME_1).Id,
                TECH_MERGE_Observations__c = 'Ancienne observation 1'
            ),
            new WorkOrder(
                Subject = 'TDP existant asset 2',
                Status = getValidWorkOrderStatus(),
                RecordTypeId = childRecordTypeId,
                AccountId = customer.Id,
                ParentWorkOrderId = parentWO.Id,
                AssetId = assetsByName.get(ASSET_NAME_2).Id,
                TECH_MERGE_Observations__c = 'Ancienne observation 2'
            )
        };

        insert children;
    }

    private static Interface_Response__c createInterfaceResponse(
        String status,
        String crmNumber,
        String erpNumber,
        String responseMessage,
        String jsonPayload
    ) {
        Interface_Response__c response = new Interface_Response__c(
            Status__c = status,
            CRM_Number__c = crmNumber,
            ERP_Number__c = erpNumber,
            Response_Message__c =
                jsonPayload != null
                    ? jsonPayload
                    : responseMessage
        );

        insert response;
        return response;
    }

    /*
     * Cette méthode permet de fonctionner dans les deux configurations :
     *
     * 1. Le trigger Interface_Response__c appelle automatiquement
     *    Intf_WorkOrderResponseHandler.
     *
     * 2. Le handler doit être appelé directement dans le test.
     *
     * Si le trigger a déjà traité la réponse, le handler n'est pas
     * exécuté une seconde fois.
     */
   
private static void processResponse(Id responseId) {

    Interface_Response__c response = [
        SELECT
            Id,
            Status__c,
            CRM_Number__c,
            ERP_Number__c,
            Response_Message__c,
            Treatment_Status__c,
            Treatment_Message__c
        FROM Interface_Response__c
        WHERE Id = :responseId
    ];

    new Intf_WorkOrderResponseHandler().handleResponses(
        new List<Interface_Response__c>{ response }
    );
}

    private static String buildTourDeParcPayload(
        String sapId,
        String status,
        List<Map<String, Object>> parcs
    ) {
        Map<String, Object> basicData = new Map<String, Object>{
            'sapid' => sapId,
            'sapaccountId' => CUSTOMER_SAP_ID,
            'type' => 'Tour_de_parc',
            'statut' => status,
            'priorite' => 'Normal',
            'agenceintervenante' => ''
        };

        Map<String, Object> payload = new Map<String, Object>{
            'basicData' => basicData,
            'parcs' => parcs
        };

        return JSON.serialize(payload);
    }

    private static Map<String, Object> buildParc(
        String assetName,
        String dateRealisation,
        String observations,
        Object kilometers
    ) {
        return new Map<String, Object>{
            'numasset' => assetName,
            'daterealisation' => dateRealisation,
            'observations' => observations,
            'Km_constat__c' => kilometers,

            // Champs inclus pour exécuter la boucle de mapping.
            // Les valeurs nulles évitent les problèmes éventuels
            // de valeurs de picklist propres à l'org.
            'TECH_SAP_Carrosserie__c' => null,
            'TECH_SAP_DocumentsAdm__c' => null,
            'TECH_SAP_EclairageBatterie__c' => null,
            'TECH_SAP_FrigoCellule__c' => null,
            'TECH_SAP_FrigoGrp__c' => null,
            'TECH_SAP_Hayon__c' => null,
            'TECH_SAP_MOTEUR__c' => null,
            'TECH_SAP_Preventif__c' => null,
                'IsFromSAP__c' => true
        };
    }

    private static Id getRecordTypeId(
        Schema.SObjectType objectType,
        String developerName
    ) {
        Schema.RecordTypeInfo recordTypeInfo =
            objectType
                .getDescribe()
                .getRecordTypeInfosByDeveloperName()
                .get(developerName);

        System.assertNotEquals(
            null,
            recordTypeInfo,
            'Le Record Type ' + developerName +
            ' doit exister dans l’org.'
        );

        return recordTypeInfo.getRecordTypeId();
    }

    /*
     * Retourne une valeur active du champ WorkOrder.Status.
     * Cela évite de dépendre d'une valeur spécifique pour les Work Orders
     * techniques créés uniquement comme données de test.
     */
    private static String getValidWorkOrderStatus() {

        List<Schema.PicklistEntry> entries =
            WorkOrder.Status
                .getDescribe()
                .getPicklistValues();

        for (Schema.PicklistEntry entry : entries) {
            if (entry.isActive()) {
                return entry.getValue();
            }
        }

        System.assert(
            false,
            'Aucune valeur active trouvée pour WorkOrder.Status.'
        );

        return null;
    }
}