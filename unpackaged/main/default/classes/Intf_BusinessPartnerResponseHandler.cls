/**
 * Created by Michael on 20-03-24.
 */
public with sharing class Intf_BusinessPartnerResponseHandler implements Intf_ResponseHandlerInterface {

    // Valeurs utilisées pour tracer le résultat du traitement de chaque message interface
    private static final String TREATMENT_OK = 'Done';
    private static final String TREATMENT_ERROR = 'Error';

    public void handleResponses(List<Interface_Response__c> newMessages) {

        // Liste des Interface_Response__c à mettre à jour en fin de traitement
        List<Interface_Response__c> interfaceResponsesToUpdate = new List<Interface_Response__c>();

        // Liste des Accounts à mettre à jour en fin de traitement
        List<Account> accountsToUpdate = new List<Account>();

        // Liste des Contacts à mettre à jour en fin de traitement
        List<Contact> contactsToUpdate = new List<Contact>();

        // Set des Ids des comptes parents concernés par les messages reçus
        // On le prépare avant la boucle principale pour faire les requêtes en bulk
        Set<Id> parentAccountIds = new Set<Id>();

        // Première boucle : identifier tous les CRM_Number__c qui sont des Accounts
        for (Interface_Response__c interfaceResponse : newMessages) {
            if (String.isBlank(interfaceResponse.CRM_Number__c)) {
                continue;
            }

            try {
                String objectAPIName = ((Id)interfaceResponse.CRM_Number__c).getSObjectType().getDescribe().getName();

                // On ne garde que les Ids des comptes
                if (objectAPIName == 'Account') {
                    parentAccountIds.add((Id)interfaceResponse.CRM_Number__c);
                }
            } catch (Exception e) {
                System.debug('======= CRM_Number__c invalide: ' + interfaceResponse.CRM_Number__c);
            }
        }

        // Map des comptes parents, utilisée ensuite pour comparer N_DUNS__c
        Map<Id, Account> parentAccountsById = new Map<Id, Account>();
        if (!parentAccountIds.isEmpty()) {
            parentAccountsById = new Map<Id, Account>([
                SELECT Id, N_DUNS__c
                FROM Account
                WHERE Id IN :parentAccountIds
            ]);
        }

        // Map des comptes enfants Compte_Site groupés par ParentId
        // Clé = Id du compte parent
        // Valeur = liste des comptes enfants de type Compte_Site
        Map<Id, List<Account>> childSitesByParentId = new Map<Id, List<Account>>();
        if (!parentAccountIds.isEmpty()) {
            for (Account childSite : [
                SELECT Id, ParentId, DUNS_SITE__c
                FROM Account
                WHERE ParentId IN :parentAccountIds
                AND RecordType.DeveloperName = 'Compte_Site'
            ]) {
                if (!childSitesByParentId.containsKey(childSite.ParentId)) {
                    childSitesByParentId.put(childSite.ParentId, new List<Account>());
                }
                childSitesByParentId.get(childSite.ParentId).add(childSite);
            }
        }

        // Boucle principale de traitement des messages interface
        for (Interface_Response__c interfaceResponse : newMessages) {

            // Enregistrement de suivi du traitement du message interface
            Interface_Response__c intRepToUpdate = new Interface_Response__c(
                Id = interfaceResponse.Id
            );

            // Détermination de l'objet porté par CRM_Number__c
            String objectAPIName = ((Id)interfaceResponse.CRM_Number__c).getSobjectType().getDescribe().getName();

            System.debug('======= Intf_BusinessPartnerResponseHandler objectAPIName: ' + objectAPIName);
            System.debug('======= Intf_BusinessPartnerResponseHandler interfaceResponse.CRM_Number__c: ' + interfaceResponse.CRM_Number__c);

            switch on interfaceResponse.Status__c {
                when 'S' {
                    // Cas succès renvoyé par l'interface

                    try {
                        if (objectAPIName == 'Account') {

                            // Si Response_Message__c contient un JSON de contacts B2B,
                            // on tente de le désérialiser puis de mettre à jour les contacts correspondants
                            
                            try {
                                List<MultiContact> contactInfos = (List<MultiContact>)JSON.deserialize(
                                    interfaceResponse.Response_Message__c,
                                    List<MultiContact>.class
                                );

                                Set<Contact> contactsB2BToUpdate = new Set<Contact>();

                                System.debug('======= Intf_BusinessPartnerResponseHandler contactInfos: ' + contactInfos);

                                for (MultiContact contactInfo : contactInfos) {
                                    contactsB2BToUpdate.add(new Contact(
                                        Id = contactInfo.salesforceContactId,
                                        SAP_ID__c = contactInfo.sapContactId,
                                        Intf_Sync_Status__c = 'Sync',
                                        Intf_Synchronisation_Message__c = null
                                    ));
                                }

                               
                                update new List<Contact>(contactsB2BToUpdate);

                            } catch (Exception e) {
                                System.debug('======= No contact info returned');
                            }

                            // Mise à jour du compte principal reçu dans CRM_Number__c
                            // On renseigne le Tech_SAP_Id__c avec ERP_Number__c
                            // et on positionne le statut de synchronisation à Sync
                            accountsToUpdate.add(new Account(
                                Id = interfaceResponse.CRM_Number__c,
                                Intf_Sync_Status__c = 'Sync',
                                Intf_Synchronisation_Message__c = null,
                                Tech_SAP_Id__c = interfaceResponse.ERP_Number__c
                            ));

                            // Recherche éventuelle d'un compte enfant de type Compte_Site
                            // lié au compte parent courant
                            Id parentId = (Id)interfaceResponse.CRM_Number__c;
                            Account parentAccount = parentAccountsById.get(parentId);

                            // On ne poursuit que si :
                            // - le parent existe dans la map
                            // - le parent a un N_DUNS__c renseigné
                            // - le parent possède au moins un enfant Compte_Site
                            if (
                                parentAccount != null &&
                                String.isNotBlank(parentAccount.N_DUNS__c) &&
                                childSitesByParentId.containsKey(parentId)
                            ) {
                                for (Account childSite : childSitesByParentId.get(parentId)) {

                                    // Si le N_DUNS__c du parent correspond au DUNS_SITE__c de l'enfant,
                                    // alors on met aussi à jour le Tech_SAP_Id__c du compte enfant
                                    if (parentAccount.N_DUNS__c == childSite.DUNS_SITE__c) {
                                        accountsToUpdate.add(new Account(
                                            Id = childSite.Id,
                                            Tech_SAP_Id__c = interfaceResponse.ERP_Number__c
                                        ));

                                        // On s'arrête au premier match trouvé
                                        break;
                                    }
                                }
                            }

                        } else {
                            // Cas où CRM_Number__c porte un Contact
                            // On met à jour le SAP_ID__c du contact
                            contactsToUpdate.add(new Contact(
                                Id = interfaceResponse.CRM_Number__c,
                                Intf_Sync_Status__c = 'Sync',
                                Intf_Synchronisation_Message__c = null,
                                SAP_ID__c = interfaceResponse.ERP_Number__c
                            ));
                        }

                        // Le message interface a été traité correctement
                        intRepToUpdate.Treatment_Status__c = TREATMENT_OK;

                    } catch (Exception e) {
                        // Une erreur s'est produite pendant le traitement du message
                        intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                        intRepToUpdate.Treatment_Message__c = e.getMessage();
                    }

                }
                when 'E' {
                    // Cas erreur renvoyé par l'interface

                    if (objectAPIName == 'Account') {
                        // Le compte est marqué en erreur avec le message retourné par l'interface
                        accountsToUpdate.add(new Account(
                            Id = interfaceResponse.CRM_Number__c,
                            Intf_Sync_Status__c = 'Error',
                            Intf_Synchronisation_Message__c = interfaceResponse.Response_Message__c
                        ));
                    } else {
                        // Le contact est marqué en erreur avec le message retourné par l'interface
                        contactsToUpdate.add(new Contact(
                            Id = interfaceResponse.CRM_Number__c,
                            Intf_Sync_Status__c = 'Error',
                            Intf_Synchronisation_Message__c = interfaceResponse.Response_Message__c
                        ));
                    }

                    // Le message interface est considéré comme traité
                    intRepToUpdate.Treatment_Status__c = TREATMENT_OK;
                }

                when else {
                    // Cas où le code statut n'est pas reconnu
                    intRepToUpdate.Treatment_Status__c = TREATMENT_ERROR;
                    intRepToUpdate.Treatment_Message__c = 'Unknown status code';
                }
            }

            // On ajoute le message interface à la liste des enregistrements à mettre à jour
            interfaceResponsesToUpdate.add(intRepToUpdate);
        }

        System.debug('======= Intf_BusinessPartnerResponseHandler accountsToUpdate: ' + accountsToUpdate);
        System.debug('======= Intf_BusinessPartnerResponseHandler contactsToUpdate: ' + contactsToUpdate);

        // DML finaux protégés pour éviter les updates sur listes vides
        if (!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
        }
        if (!contactsToUpdate.isEmpty()) {
            update contactsToUpdate;
        }
        if (!interfaceResponsesToUpdate.isEmpty()) {
            update interfaceResponsesToUpdate;
        }
    }

    // Classe utilisée pour désérialiser le JSON des contacts renvoyés par l'interface
    public class MultiContact {
        public String salesforceContactId { get; set; }
        public String sapContactId { get; set; }
    }
}