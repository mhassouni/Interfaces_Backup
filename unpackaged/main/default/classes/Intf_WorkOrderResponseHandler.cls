/**
 * Created by Michael on 20-03-24.
 */

public with sharing class Intf_WorkOrderResponseHandler implements Intf_ResponseHandlerInterface {

    private static final String OK_SAP_STATUS = 'S';
    private static final String ERROR_SAP_STATUS = 'E';
    private static final String INCOMING_SAP_STATUS = 'I';
    private static final String TREATMENT_OK = 'Done';
    private static final String TREATMENT_ERROR = 'Error';
    private static final String WO_RECTYPE_YARD_CHECK = 'Tour_de_parc';
    private static final String WO_RECTYPE_YARD_CHECK_RO = 'Tour_de_parc_Lecture_Seule';
    private static final String WO_RECTYPE_YARD_CHECK_HAT = 'Tour_de_parc_Chapeau';

    // Champs enrichis envoyés par Talend dans chaque bloc parcs du Tour de parc.
    private static final Set<String> TDP_TECH_REPORT_FIELDS = new Set<String>{
        'TECH_SAP_Carrosserie__c',
        'TECH_SAP_DocumentsAdm__c',
        'TECH_SAP_EclairageBatterie__c',
        'TECH_SAP_FrigoCellule__c',
        'TECH_SAP_FrigoGrp__c',
        'TECH_SAP_Hayon__c',
        'TECH_SAP_MOTEUR__c',
        'TECH_SAP_Preventif__c',
         'Km_constat__c'
    };

    private static Map<String,String> agenceIdsByNames = new Map<String,String>();
    private static Map<String,String> accountIdsBySapAccountIds = new Map<String,String>();
    private static Map<String,String> assetIdsByNames = new Map<String,String>();
	private static Map<String, Asset> assetsByNames = new Map<String, Asset>();
    private static Map<String,Workorder> workOrdersBySapIds = new Map<String,Workorder>();
    private static Map<String,Workorder> parentWorkOrdersBySapIds = new Map<String,Workorder>();

    private static Id woRecTypeROId = Schema.SObjectType.WorkOrder.getRecordTypeInfosByDeveloperName().get(WO_RECTYPE_YARD_CHECK_RO).getRecordTypeId();
    private static Id woRecTypeHATId = Schema.SObjectType.WorkOrder.getRecordTypeInfosByDeveloperName().get(WO_RECTYPE_YARD_CHECK_HAT).getRecordTypeId();

    public void handleResponses(List<Interface_Response__c> newMessages) {

        //We receive from SAP no need to send it back !!!
        Intf_Framework_Triggers.handlerBypass('sendWorkOrderToSAP');

        List<Interface_Response__c> interfaceResponsesToUpdate = new List<Interface_Response__c>();
        List<WorkOrder> workordersToUpdate = new List<WorkOrder>();

        populateWorkOrderMaps(newMessages);

        for (Interface_Response__c interfaceResponse : newMessages) {

            Interface_Response__c intRepToUpdate = new Interface_Response__c(
                    Id = interfaceResponse.Id
            );

            switch on interfaceResponse.Status__c {
                when 'S' {
                    // Success

                    try {
                        workordersToUpdate.add(new WorkOrder(
                                Id = interfaceResponse.CRM_Number__c,
                                Intf_Sync_Status__c = 'Sync',
                                Intf_Synchronisation_Message__c = null,
                                SAP_ID__c = interfaceResponse.ERP_Number__c

                        ));

                        intRepToUpdate.Treatment_Status__c = TREATMENT_OK;

                    } catch (Exception e) {
                        intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                        intRepToUpdate.Treatment_Message__c = e.getMessage();
                    }

                }
                when 'E' {
                    // Errors

                    workordersToUpdate.add(new WorkOrder(
                            Id = interfaceResponse.CRM_Number__c,
                            Intf_Sync_Status__c = 'Error',
                            Intf_Synchronisation_Message__c = interfaceResponse.Response_Message__c
                    ));

                    intRepToUpdate.Treatment_Status__c = TREATMENT_OK;
                }
                when 'I' {
                    // Tour de parce et changement de status
                    System.debug('===================== Intf_WorkOrderResponseHandler handleResponses Tour de parce et changement de status');

                    try {
                        System.debug('===================== Intf_WorkOrderResponseHandler handleResponses workOrderSAPMessage : ' + interfaceResponse.Response_Message__c);
                        Intf_WorkOrderSAPMessage workOrderSAPMessage = (Intf_WorkOrderSAPMessage)JSON.deserialize(interfaceResponse.Response_Message__c, Intf_WorkOrderSAPMessage.class);
                        Map<String, Map<String, Object>> rawParcsByAssetName = getRawParcsByAssetName(interfaceResponse.Response_Message__c);
                        System.debug('===================== Intf_WorkOrderResponseHandler handleResponses workOrderSAPMessage : ' + workOrderSAPMessage);

                        String sapId = workOrderSAPMessage.basicData.sapid;
                        if (String.isBlank(sapId)) { throw new Intf_Exception('Pas de SAP Id pour le workorder '); }

                     //   if (!accountIdsBySapAccountIds.containsKey(workOrderSAPMessage.basicData.sapaccountId)) { throw new Intf_Exception('Pas de compte correspondant au sap id ' + workOrderSAPMessage.basicData.sapaccountId + ' dans Salesforce'); }

                        if (workOrderSAPMessage.basicData.type == WO_RECTYPE_YARD_CHECK) {
                            System.debug('===================== Intf_WorkOrderResponseHandler handleResponses Tour de parc confirmed');

                            // Check if parent WO exists

                            if (!parentWorkOrdersBySapIds.containsKey(sapId)) {
                                // Create new HAT WO + children WO
                                WorkOrder parentWO = new WorkOrder(
                                    Status = workOrderSAPMessage.basicData.statut,
                                    RecordTypeId = woRecTypeHATId,
                                    AccountId = accountIdsBySapAccountIds.get(workOrderSAPMessage.basicData.sapaccountId),
                                    Agence_Intervenante__c = workOrderSAPMessage.basicData.agenceintervenante != '' ? workOrderSAPMessage.basicData.agenceintervenante : null,
                                    SAP_ID__c = sapId,
                                    Intf_Sync_Status__c = 'Sync'
                                );
                                insert parentWO;
                            
                                List<WorkOrder> childrenWOs = new List<WorkOrder>();
                                Datetime latestDateRealisation;
                                
                                for (Intf_WorkOrderSAPMessage.Parc parc : workOrderSAPMessage.parcs) {
                            
                                    if (!assetIdsByNames.containsKey(parc.numasset)) {
                                        throw new Intf_Exception('Pas d\'asset portant le numéro ' + parc.numasset + ' dans Salesforce');
                                    }
                            
                                    Datetime dateRealisation = getDateTimeFromString(parc.daterealisation);
                            
                                    WorkOrder childWO = new WorkOrder(
                                        Status = workOrderSAPMessage.basicData.statut,
                                        RecordTypeId = woRecTypeROId,
                                        AccountId = parentWO.AccountId,
                                        ParentWorkOrderId = parentWO.Id,
                                        Agence_Intervenante__c = parentWO.Agence_Intervenante__c,
                                        TECH_MERGE_Observations__c = parc.observations,
                                        AssetId = assetIdsByNames.get(parc.numasset),
                                        Date_de_realisation__c = dateRealisation
                                    );
                                    applyTdpTechReportFields(childWO, rawParcsByAssetName.get(parc.numasset));
                                    childrenWOs.add(childWO);
                            
                                    if (dateRealisation != null && (latestDateRealisation == null || dateRealisation > latestDateRealisation)) {
                                        latestDateRealisation = dateRealisation;
                                    }
                                }
                            
                                insert childrenWOs;
                            
                                // Mettre à jour la date du parent avec la date la plus récente
                                parentWO.Date_de_realisation__c = latestDateRealisation;
                                update parentWO;
                            
                                // Si le TDP est terminé, mettre à jour les assets
                                if (workOrderSAPMessage.basicData.statut == 'Terminé') {
                                    Map<Id, Asset> assetsToUpdate = new Map<Id, Asset>();
                            
                                    for (WorkOrder childWO : childrenWOs) {
                                        if (childWO.AssetId != null && childWO.Date_de_realisation__c != null) {
                                            assetsToUpdate.put(
                                                childWO.AssetId,
                                                new Asset(
                                                    Id = childWO.AssetId,
                                                    Date_du_dernier_tour_de_parc__c = childWO.Date_de_realisation__c.date()
                                                )
                                            );
                                        }
                                    }
                            
                                    if (!assetsToUpdate.isEmpty()) {
                                        update assetsToUpdate.values();
                                    }
                                }
} else {
                               //Update on yard check

                                Map<String, WorkOrder> workordersByAssetNames = new Map<String, WorkOrder>();
                                Map<Id, Asset> assetsToUpdate = new Map<Id, Asset>();
                                List<WorkOrder> childWOsToUpdate = new List<WorkOrder>();
                                Datetime latestDateRealisation;
                                
                                WorkOrder parentWO = parentWorkOrdersBySapIds.get(sapId);
                                for (WorkOrder wo : [
                                    SELECT Id, AssetId, Asset.Name, Status, TECH_MERGE_Observations__c
                                    FROM WorkOrder
                                    WHERE ParentWorkOrderId = :parentWO.Id
                                ]) {
                                    workordersByAssetNames.put(wo.Asset.Name, wo);
                                }
                                
                                for (Intf_WorkOrderSAPMessage.Parc parc : workOrderSAPMessage.parcs) {
                                    WorkOrder wo = workordersByAssetNames.get(parc.numasset);
                                
                                    if (wo != null) {
                                        Datetime dateRealisation = getDateTimeFromString(parc.daterealisation);
                                
                                        wo.TECH_MERGE_Observations__c = parc.observations;
                                        wo.Status = workOrderSAPMessage.basicData.statut;
                                        wo.Date_de_realisation__c = dateRealisation;
                                        applyTdpTechReportFields(wo, rawParcsByAssetName.get(parc.numasset));
                                        childWOsToUpdate.add(wo);
                                
                                        if (dateRealisation != null && (latestDateRealisation == null || dateRealisation > latestDateRealisation)) {
                                            latestDateRealisation = dateRealisation;
                                        }
                                            if (wo.AssetId != null && dateRealisation != null) {
                                            Asset currentAsset = assetsByNames.get(parc.numasset);
                                            Date newDate = dateRealisation.date();
                                        
                                            if (
                                                currentAsset != null &&
                                                (
                                                    currentAsset.Date_du_dernier_tour_de_parc__c == null ||
                                                    currentAsset.Date_du_dernier_tour_de_parc__c < newDate
                                                )
                                            ) {
                                                assetsToUpdate.put(
                                                    wo.AssetId,
                                                    new Asset(
                                                        Id = wo.AssetId,
                                                        Date_du_dernier_tour_de_parc__c = newDate
                                                    )
                                                );
                                            }
                                        }
                                       /* if (wo.AssetId != null && dateRealisation != null) {
                                            assetsToUpdate.put(
                                                wo.AssetId,
                                                new Asset(
                                                    Id = wo.AssetId,
                                                    Date_du_dernier_tour_de_parc__c = dateRealisation.date()
                                                )
                                            );
                                        } */
                                    }
                                }
                                
                                parentWO.Status = workOrderSAPMessage.basicData.statut;
                                parentWO.Date_de_realisation__c = latestDateRealisation;
                                
                                update parentWO;
                                
                                if (!childWOsToUpdate.isEmpty()) {
                                    update childWOsToUpdate;
                                }
                                
                                if (!assetsToUpdate.isEmpty()) {
                                    update assetsToUpdate.values();
                                }
                            }

                        } else {

                            Id woRecordTypeId = Schema.SObjectType.WorkOrder.getRecordTypeInfosByDeveloperName().get(workOrderSAPMessage.basicData.type).getRecordTypeId();
                            System.debug('===================== Intf_WorkOrderResponseHandler handleResponses workOrderSAPMessage : ' + workOrderSAPMessage);
                            System.debug('===================== Intf_WorkOrderResponseHandler handleResponses workOrderSAPMessage.basicData.type : ' + workOrderSAPMessage.basicData.type);
                            System.debug('===================== Intf_WorkOrderResponseHandler handleResponses woRecordTypeId : ' + woRecordTypeId);
                            Intf_WorkOrderSAPMessage.Parc parc = workOrderSAPMessage.parcs[0];
                            if (parc == null) { throw new Intf_Exception('Aucune information de Parc dans le message !');}
                            // if (!assetIdsByNames.containsKey(parc.numasset)) { throw new Intf_Exception('Pas d\'asset portant le numéro ' + parc.numasset + ' dans Salesforce'); }
                            System.debug('===================== Intf_WorkOrderResponseHandler handleResponses agetDateTimeFromString(parc.daterealisation) : ' + getDateTimeFromString(parc.daterealisation));
                            Datetime datetimeInfo = getDateTimeFromString(parc.daterealisation);
                            WorkOrder wo = new WorkOrder(
                                    Status = workOrderSAPMessage.basicData.statut,
                                    //RecordTypeId = woRecordTypeId,
                                    //AccountId = accountIdsBySapAccountIds.get(workOrderSAPMessage.basicData.sapaccountId),
                                    Agence_Intervenante__c =  workOrderSAPMessage.basicData.agenceintervenante != '' ? workOrderSAPMessage.basicData.agenceintervenante : null,
                                    TECH_MERGE_Observations__c = parc.observations,
                                    // AssetId = assetIdsByNames.get(parc.numasset),
                                    // Travaux_demandes__c = parc.notetravaux,
                                    Precisions_Long__c = parc.realtravaux,
                                    //Organe_controler__c = parc.organe,
                                    Priority = workOrderSAPMessage.basicData.priorite,
                                    SAP_ID__c = sapId,
                                    // Date_Heure_De_transmission__c = datetimeInfo,
                                    // Date_Heure_Appel_technicien__c = datetimeInfo,
                                    Earliest_Start_Permitted__c = getDateTimeFromString(workOrderSAPMessage.basicData.earliestStartPermitted),
                                    Date_de_realisation__c = getDateTimeFromString(parc.daterealisation),
                                    Description = workOrderSAPMessage.basicData.titreordre,
                                    // Lieu_Intervention__c = workOrderSAPMessage.basicData.lieuIntervention,
                                    //TODO Voir avec Roméo comment gérer ces 2 champs
                                    //Parc_Assistance__c = assetIdsByNames.get(parc.numasset),
                                    //Parc_Relais__c = assetIdsByNames.get(parc.numasset),
                                    StartDate = getDateTimeFromString(workOrderSAPMessage.basicData.startDate),
                                    EndDate = getDateTimeFromString(workOrderSAPMessage.basicData.endDate),
                                    Nom_du_technicien__c = workOrderSAPMessage.basicData.nomTechnicien,
                                    Origine__c = workOrderSAPMessage.basicData.origine,
                                    type_OE__c = workOrderSAPMessage.basicData.typeOE,
                                    Anomalie__c = workOrderSAPMessage.basicData.anomalie
                                    // Intervenant__c = workOrderSAPMessage.basicData.intervenant,
                                    // Intervenant_Externe_txt__c = workOrderSAPMessage.basicData.intervenantExterne,
                                   /* Date_Heure_Depart__c = getDateTimeFromString(workOrderSAPMessage.basicData.datetimeDepart),
                                    Date_Heure_Arrivee__c = getDateTimeFromString(workOrderSAPMessage.basicData.datetimeArrivee),
                                    Date_Heure_Fin__c = getDateTimeFromString(workOrderSAPMessage.basicData.datetimeFin),
                                    Date_Heure_Retour__c = getDateTimeFromString(workOrderSAPMessage.basicData.datetimeRetour)*/
                            
                                    // Raison_de_fermeture__c = workOrderSAPMessage.basicData.raisonFermeture
                            );
                            putDatetimeIfPresent(wo, 'Date_Heure_Depart__c',  workOrderSAPMessage.basicData.datetimeDepart);
                            putDatetimeIfPresent(wo, 'Date_Heure_Arrivee__c', workOrderSAPMessage.basicData.datetimeArrivee);
                            putDatetimeIfPresent(wo, 'Date_Heure_Fin__c',     workOrderSAPMessage.basicData.datetimeFin);
                            putDatetimeIfPresent(wo, 'Date_Heure_Retour__c',  workOrderSAPMessage.basicData.datetimeRetour);
                            
                            if (String.isNotBlank(workOrderSAPMessage.basicData.sapaccountId)) {
   							 wo.AccountId = accountIdsBySapAccountIds.get(workOrderSAPMessage.basicData.sapaccountId);
							}
                            upsert wo SAP_ID__c;
                        }

                        intRepToUpdate.Treatment_Status__c = TREATMENT_OK;


                    } catch (Exception e) {

                        intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                        intRepToUpdate.Treatment_Message__c = e.getMessage();
                        System.debug('===================== Intf_WorkOrderResponseHandler handleResponses Exception: ' + e.getMessage());
                        System.debug('===================== Intf_WorkOrderResponseHandler handleResponses Exception: ' + e);
                    }

                }
                when else {
                    // Code inconnu

                    intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                    intRepToUpdate.Treatment_Message__c = 'Unknown status code';

                }
            }
            interfaceResponsesToUpdate.add(intRepToUpdate);

        }

        update workordersToUpdate;
        update interfaceResponsesToUpdate;

    }

    private static Map<String, Map<String, Object>> getRawParcsByAssetName(String responseMessage) {
        Map<String, Map<String, Object>> rawParcsByAssetName = new Map<String, Map<String, Object>>();

        if (String.isBlank(responseMessage)) { return rawParcsByAssetName; }

        Object rawPayload = JSON.deserializeUntyped(responseMessage);
        if (!(rawPayload instanceof Map<String, Object>)) { return rawParcsByAssetName; }

        Map<String, Object> payload = (Map<String, Object>)rawPayload;
        Object rawParcs = payload.get('parcs');
        if (!(rawParcs instanceof List<Object>)) { return rawParcsByAssetName; }

        for (Object rawParc : (List<Object>)rawParcs) {
            if (!(rawParc instanceof Map<String, Object>)) { continue; }

            Map<String, Object> parcData = (Map<String, Object>)rawParc;
            Object rawAssetName = parcData.get('numasset');
            String assetName = rawAssetName == null ? null : String.valueOf(rawAssetName);

            if (String.isNotBlank(assetName)) {
                rawParcsByAssetName.put(assetName, parcData);
            }
        }

        return rawParcsByAssetName;
    }

   private static void applyTdpTechReportFields(WorkOrder wo, Map<String, Object> parcData) {
    if (wo == null || parcData == null) {
        return;
    }

    Map<String, Schema.SObjectField> woFieldsByApiName = Schema.SObjectType.WorkOrder.fields.getMap();

    for (String fieldApi : TDP_TECH_REPORT_FIELDS) {
        // containsKey évite d'écraser une valeur existante si Talend n'envoie pas encore le champ.
        if (!parcData.containsKey(fieldApi) || !woFieldsByApiName.containsKey(fieldApi)) {
            continue;
        }

        Object rawValue = parcData.get(fieldApi);
        Schema.DescribeFieldResult fieldDescribe = woFieldsByApiName.get(fieldApi).getDescribe();

        Object convertedValue = convertJsonValueToWorkOrderFieldType(rawValue, fieldDescribe);

        wo.put(fieldApi, convertedValue);
    }
}

private static Object convertJsonValueToWorkOrderFieldType(
    Object rawValue,
    Schema.DescribeFieldResult fieldDescribe
) {
    if (rawValue == null) {
        return null;
    }

    String valueAsString = String.valueOf(rawValue).trim();

    if (String.isBlank(valueAsString)) {
        return null;
    }

    Schema.DisplayType fieldType = fieldDescribe.getType();

    try {
        if (
            fieldType == Schema.DisplayType.Double ||
            fieldType == Schema.DisplayType.Currency ||
            fieldType == Schema.DisplayType.Percent
        ) {
            return Decimal.valueOf(valueAsString);
        }

        if (fieldType == Schema.DisplayType.Integer) {
            return Integer.valueOf(valueAsString);
        }

        if (fieldType == Schema.DisplayType.Boolean) {
            return Boolean.valueOf(valueAsString);
        }

        if (fieldType == Schema.DisplayType.Date) {
            return Date.valueOf(valueAsString);
        }

        if (fieldType == Schema.DisplayType.DateTime) {
            return DateTime.valueOf(valueAsString);
        }

        // Pour les champs texte, picklist, textarea, etc.
        return convertJsonValueToWorkOrderText(rawValue);

    } catch (Exception e) {
        System.debug(
            LoggingLevel.WARN,
            'Erreur conversion champ WorkOrder. Type=' + fieldType +
            ', valeur=' + valueAsString +
            ', erreur=' + e.getMessage()
        );

        // On évite de faire planter tout le traitement.
        // Si la conversion échoue, on ne renseigne pas le champ.
        return null;
    }
}

    private static String convertJsonValueToWorkOrderText(Object rawValue) {
        if (rawValue == null) { return null; }

        if (rawValue instanceof List<Object>) {
            List<String> values = new List<String>();
            for (Object item : (List<Object>)rawValue) {
                if (item != null && String.isNotBlank(String.valueOf(item))) {
                    values.add(String.valueOf(item));
                }
            }

            return values.isEmpty() ? null : String.join(values, '\n');
        }

        String textValue = String.valueOf(rawValue);
        return String.isBlank(textValue) ? null : textValue;
    }

    private static void putDatetimeIfPresent(SObject rec, String fieldApi, String rawValue) {
        if (!String.isBlank(rawValue)) {
            rec.put(fieldApi, getDateTimeFromString(rawValue));
        }
    }
    private static void populateWorkOrderMaps(List<Interface_Response__c> newMessages) {

        Set<String> accountSAPIds = new Set<String>();
        Set<String> assetNames = new Set<String>();
        Set<String> sapWoIds = new Set<String>();
        Set<String> agencies = new Set<String>();

        for (Interface_Response__c interfaceResponse : newMessages) {
            if (interfaceResponse.Status__c == 'I') {
                try {

                    Intf_WorkOrderSAPMessage workOrderSAPMessage = (Intf_WorkOrderSAPMessage)JSON.deserialize(interfaceResponse.Response_Message__c, Intf_WorkOrderSAPMessage.class);
                    System.debug('===================== workOrderSAPMessage :' + workOrderSAPMessage);
                    if (!String.isBlank(workOrderSAPMessage.basicData.sapaccountId)) {
    				accountSAPIds.add(workOrderSAPMessage.basicData.sapaccountId);
					}
                    //accountSAPIds.add(workOrderSAPMessage.basicData.sapaccountId);
                    sapWoIds.add(workOrderSAPMessage.basicData.sapid);
                    agencies.add(workOrderSAPMessage.basicData.agenceintervenante);

                    for (Intf_WorkOrderSAPMessage.Parc parc : workOrderSAPMessage.parcs) {
                        assetNames.add(parc.numasset);
                    }

                } catch (Exception e) {
                    // Not important just trying to get some Ids from message for bulkification
                    System.debug('===================== Cannot deserialize');
                }
            }
        }

        for (Account agency : [SELECT Id, Name FROM Account WHERE RecordType.DeveloperName = 'Agence_PF' AND Name in :agencies]) {
            agenceIdsByNames.put(agency.Name, agency.Id);
        }

        System.debug('accountSAPIds : ' + accountSAPIds);
        for (Account account : [SELECT Id, Name, Tech_SAP_Id__c FROM Account WHERE Tech_SAP_Id__c in :accountSAPIds limit 49000]  ) {
            accountIdsBySapAccountIds.put(account.Tech_SAP_Id__c, account.Id);
        }

        for (WorkOrder parentWO : [SELECT Id, Status, SAP_ID__c FROM WorkOrder WHERE SAP_ID__c in :sapWoIds AND RecordTypeId = :woRecTypeHATId limit 49000]) {
            parentWorkOrdersBySapIds.put(parentWO.SAP_ID__c, parentWO);
        }

        for (WorkOrder workOrder : [SELECT Id, Status, SAP_ID__c FROM WorkOrder WHERE SAP_ID__c in :sapWoIds AND RecordTypeId <> :woRecTypeHATId limit 49000]) {
            workOrdersBySapIds.put(workOrder.SAP_ID__c, workOrder);
        }

        for (Asset asset : [SELECT Id, Name, Date_du_dernier_tour_de_parc__c FROM Asset WHERE Name in :assetNames LIMIT 49000]) {
    		assetIdsByNames.put(asset.Name, asset.Id);
    		assetsByNames.put(asset.Name, asset);
		}

    }

    private static Datetime getDateTimeFromString(String dateStr) {

        if (String.isBlank(dateStr)) { return null; }

        Integer year;
        Integer month;
        Integer day;
        Integer hour;
        Integer minute;
        Integer second;

        try {

            year = Integer.valueOf(dateStr.substring(0,4));
            month = Integer.valueOf(dateStr.substring(4,6));
            day = Integer.valueOf(dateStr.substring(6,8));
            hour = Integer.valueOf(dateStr.substring(8,10));
            minute = Integer.valueOf(dateStr.substring(10,12));
            second = Integer.valueOf(dateStr.substring(12,14));

//            System.debug ('==== year : ' + year);
//            System.debug ('==== month : ' + month);
//            System.debug ('==== day : ' + day);
//            System.debug ('==== hour : ' + hour);
//            System.debug ('==== minute : ' + minute);
//            System.debug ('==== second : ' + second);

            return Datetime.newInstance(year, month, day, hour, minute, second);

        } catch (Exception e) {
            throw new Intf_Exception('Error invalid date received. Please check date received in JSON. Value received: ' + dateStr);
        }

    }

}