/**
 * Created by Michael on 06-03-24.
 */

public with sharing class Intf_BusinessPartnerSchemaBuilder {

    private static Account account;
    private static Contact contact;
    private static Opportunity opportunity;
    private static InvolvedStakeholder__c involvedStakeholder;
    private static SalesAreaData__c salesAreaData;
    private static Framework_Agreement__c frameworkAgreement;
    private static String pays;
    // private static String chosenEntity;

    private static final String PARTNER_FUNCTION_INVOICE = 'Facturation';
    private static final String PARTNER_FUNCTION_DELIVERY = 'Livraison';
    private static final String PARTNER_ROLE_B2C_DEFAULT = 'Donneur d\'ordre';
    private static final String LANGUAGE_DEFAULT = 'FR';
    private static final String PARTNER_CLASS_B2B_DEFAULT = '01';
    private static final String CONTACT_SALUTATION_B2B_DEFAULT = '003';
    private static final String B2B_PAYMENT_TYPE = 'F00';
    private static final String B2B_PAYMENT_METHOD = 'P';
    private static final String B2B_DIVISON = 'Z1';
    private static final String B2B_DISTRIBUTION_CHANNEL = '10';
    private static final String FINANCIAL_LANGUAGE = 'FR';
    private static final String FINANCIAL_DEP_COUNTRY = 'FR';
    private static final String FINANCIAL_CUST_TAX_CAT = 'MWST';
    private static final String FINANCIAL_CUST_TAX_CLASS = '1';
    private static final String PAYMENT_TYPE = 'Fin de mois';
    private static final String INVOICE_DATE = 'Z1';
    private static final String GROUPING_TYPE = 'Z01';
    private static final String INVOICE_GROUPING = 'RF';

    public class BusinessPartnerMsg {

        public String messid { get; set; }
        public String salesforceId { get; set; }
        public String sapId { get; set; }
        public BasicData BasicData;
        public AdditionnalData AdditionnalData;
        public FinancialData FinancialData;
//        public ContactInfo ContactInfo;
        public List<Address> Addresses { get; set; }
        public List<ContactSAP> Contacts { get; set; }

        public BusinessPartnerMsg(Opportunity oppy, Account acc, InvolvedStakeholder__c involvedStakeh, SalesAreaData__c sad, Framework_Agreement__c fag, Map<Id, Contact> cntcts, Map<Id, List<String>> rolesByCntctIds) {
            this(oppy, acc, involvedStakeh, sad, fag, cntcts, rolesByCntctIds, false);
        }

        public BusinessPartnerMsg(Opportunity oppy, Account acc, InvolvedStakeholder__c involvedStakeh, SalesAreaData__c sad, Framework_Agreement__c fag, Map<Id, Contact> cntcts, Map<Id, List<String>> rolesByCntctIds, Boolean includeContactsWithoutRoleContact) {

            System.debug('========================== Intf_BusinessPartnerSchemaBuilder BusinessPartnerMsg sad: ' + sad);
            System.debug('========================== Intf_BusinessPartnerSchemaBuilder BusinessPartnerMsg Account: ' + acc);

            account = acc;
            opportunity = oppy;
            involvedStakeholder = involvedStakeh;
            salesAreaData = sad;
            frameworkAgreement = fag;

            this.messid = Intf_GenerallntService.getUMessageId();
            this.salesforceId = account.Id;
            this.sapId = account.Tech_SAP_Id__c;

            this.BasicData = getB2BBasicData();
            this.AdditionnalData = getB2BAdditionnalData();
            this.FinancialData = getB2BFinancialData();
//            this.ContactInfo = getB2BContactInfo();
            this.Addresses = getB2BAddresses();
            this.Contacts = getB2BContacts(cntcts, rolesByCntctIds, includeContactsWithoutRoleContact);
        }

        public BusinessPartnerMsg(Opportunity oppy, Contact cntct, SalesAreaData__c sad) {

            System.debug('=============================== Intf_BusinessPartnerSchemaBuilder BusinessPartnerMsg B2C SAD: ' + sad);

//            account = account;
            opportunity = oppy;
            contact = cntct;
            salesAreaData = sad;

            this.messid = Intf_GenerallntService.getUMessageId();
            this.salesforceId = contact.Id;
            this.sapId = contact.SAP_ID__c;
            this.BasicData = getB2CBasicData();
            this.Addresses = getB2CAddresses();
            this.FinancialData = getB2CFinancialData();
            this.AdditionnalData = getB2CAdditionnalData();
        }
    }

    public class BusinessPartnerB2BCompositeMsg {

    public String sapId { get; set; }
    public String salesforceId { get; set; }
    public String messid { get; set; }

    public BusinessPartnerMsg Compte_C { get; set; }
    public List<BusinessPartnerMsgWithoutContacts> Compte_S { get; set; }

    public BusinessPartnerB2BCompositeMsg(
        Opportunity oppy,
        Account compteC,
        List<Account> comptesS,
        InvolvedStakeholder__c involvedStakeholderC,
        List<InvolvedStakeholder__c> involvedStakeholdersS,
        SalesAreaData__c sad,
        Framework_Agreement__c fag,
        Map<Id, Contact> cntcts,
        Map<Id, List<String>> rolesByCntctIds
    ) {
        this.Compte_C = new BusinessPartnerMsg(
            oppy,
            compteC,
            involvedStakeholderC,
            sad,
            fag,
            cntcts,
            rolesByCntctIds
        );

        /*
         * Champs ajoutés à la racine du payload pour compatibilité Talend.
         * Ils reprennent les valeurs du Compte_C.
         */
        this.sapId = this.Compte_C.sapId;
        this.salesforceId = this.Compte_C.salesforceId;
        this.messid = this.Compte_C.messid;

        this.Compte_S = new List<BusinessPartnerMsgWithoutContacts>();

        if (comptesS == null || comptesS.isEmpty()) {
            return;
        }

        Map<Id, InvolvedStakeholder__c> stakeholderByCompteSId = new Map<Id, InvolvedStakeholder__c>();

        if (involvedStakeholdersS != null) {
            for (InvolvedStakeholder__c involvedStakeholderS : involvedStakeholdersS) {
                if (
                    involvedStakeholderS != null &&
                    involvedStakeholderS.InvolvedAccount__c != null &&
                    !stakeholderByCompteSId.containsKey(involvedStakeholderS.InvolvedAccount__c)
                ) {
                    stakeholderByCompteSId.put(
                        involvedStakeholderS.InvolvedAccount__c,
                        involvedStakeholderS
                    );
                }
            }
        }

        Set<Id> comptesSAlreadyAdded = new Set<Id>();

        for (Account compteS : comptesS) {
            if (
                compteS == null ||
                comptesSAlreadyAdded.contains(compteS.Id) ||
                !mustSendCompteS(compteC, compteS)
            ) {
                continue;
            }

            this.Compte_S.add(
                new BusinessPartnerMsgWithoutContacts(
                    oppy,
                    compteS,
                    stakeholderByCompteSId.get(compteS.Id),
                    sad,
                    fag
                )
            );

            comptesSAlreadyAdded.add(compteS.Id);
        }
    }
}

    public class BusinessPartnerContactUpdateCompositeMsg {

        public String sapId { get; set; }
        public String salesforceId { get; set; }
        public String messid { get; set; }

        public BusinessPartnerMsg Compte_C { get; set; }
        public List<BusinessPartnerMsgWithoutContacts> Compte_S { get; set; }

        public BusinessPartnerContactUpdateCompositeMsg(
            Account compteC,
            Map<Id, Contact> cntcts,
            Map<Id, List<String>> rolesByCntctIds
        ) {
            /*
             * Payload dédiée à la modification Contact B2B hors contexte Opportunité.
             * On garde le format Talend Compte_C / Compte_S, avec Compte_S vide.
             */
            this.Compte_C = new BusinessPartnerMsg(
                new Opportunity(),
                compteC,
                new InvolvedStakeholder__c(),
                new SalesAreaData__c(),
                new Framework_Agreement__c(),
                cntcts,
                rolesByCntctIds,
                true
            );

            this.sapId = this.Compte_C.sapId;
            this.salesforceId = this.Compte_C.salesforceId;
            this.messid = this.Compte_C.messid;
            this.Compte_S = new List<BusinessPartnerMsgWithoutContacts>();
        }
    }

    public class BusinessPartnerMsgWithoutContacts {

        public String messid { get; set; }
        public String salesforceId { get; set; }
        public String sapId { get; set; }

        public BasicData BasicData;
        public AdditionnalData AdditionnalData;
        public FinancialData FinancialData;
        public List<Address> Addresses { get; set; }

        public BusinessPartnerMsgWithoutContacts(
            Opportunity oppy,
            Account acc,
            InvolvedStakeholder__c involvedStakeh,
            SalesAreaData__c sad,
            Framework_Agreement__c fag
        ) {
            account = acc;
            opportunity = oppy;
            involvedStakeholder = involvedStakeh;
            salesAreaData = sad;
            frameworkAgreement = fag;

            this.messid = Intf_GenerallntService.getUMessageId();
            this.salesforceId = account.Id;
            this.sapId = account.Tech_SAP_Id__c;

            this.BasicData = getB2BBasicData();
            this.AdditionnalData = getB2BAdditionnalData();
            this.FinancialData = getB2BFinancialData();
            this.Addresses = getB2BAddresses();
        }
    }

    private static List<ContactSAP> getB2BContacts(Map<Id, Contact> cntcts, Map<Id, List<String>> rolesByContactIds) {
        return getB2BContacts(cntcts, rolesByContactIds, false);
    }

    private static List<ContactSAP> getB2BContacts(Map<Id, Contact> cntcts, Map<Id, List<String>> rolesByContactIds, Boolean includeContactsWithoutRoleContact) {

        List<ContactSAP> contacts = new List<ContactSAP>();

        Integer index = 1;
        if (cntcts == null || cntcts.isEmpty()) { return contacts; }

        for (Contact contact : cntcts.values()) {

            List<String> relCat = rolesByContactIds == null ? null : rolesByContactIds.get(contact.Id);
            Boolean hasRoleContact = relCat != null && !relCat.isEmpty();

            // En modification Contact B2B, on doit envoyer le contact même sans RoleContact__c.
            if (hasRoleContact || includeContactsWithoutRoleContact == true) {
                String relCatString = hasRoleContact ? String.join(relCat, ',') : contact.Role__c;

                ContactSAP contactSAP = new ContactSAP();
                contactSAP.contactInfo = new ContactInfo(contact);
                contactSAP.contactRel = new ContactRel(contact, index, relCatString);

                contacts.add(contactSAP);
                index++;
            }
//            String relCatString = relCat != null ? String.join(relCat, ',') : null;
        }

        return contacts;
    }

    private static BasicData getB2CBasicData() {

        BasicData basicData = new BasicData();

        String searchTerm = (contact.FirstName == null ? '-' : contact.FirstName) + contact.LastName;
        pays = contact.PaysFacturation__c == 'GUADELOUPE' || contact.PaysFacturation__c == 'MARTINIQUE' || contact.PaysFacturation__c == 'REUNION' ? 'FRANCE' : contact.PaysFacturation__c;

        basicData.category = 1;
        basicData.salutation = String.isNotBlank(contact.Salutation) ? contact.Salutation : 'Monsieur';
        basicData.lastname = contact.LastName;
        basicData.firstname = contact.FirstName;
        basicData.phone = contact.Telephone_fixe__c;
        basicData.mobilePhone = contact.MobilePhone;
        basicData.emailAddress = contact.Email;
        basicData.paymentType = PAYMENT_TYPE;
        basicData.grouping = 'PF07';
        basicData.partnerRole = PARTNER_ROLE_B2C_DEFAULT;
        basicData.searchTerm = searchTerm.length() >= 20 ? searchTerm.left(20) : searchTerm;
        // basicData.legalEntity = salesAreaData.LegalEntityCode__c;
        basicData.legalEntity = business_area__mdt.getInstance(pays)?.CompanyCode__c;
        basicData.codeLang = String.isBlank(contact.TECH_SAP_Language__c) ? LANGUAGE_DEFAULT : contact.TECH_SAP_Language__c;
		basicData.IdNationalType = contact.ID_national_1_type__c;
        basicData.IDNationalValeur = contact.ID_national_1_Valeur__c;
        return basicData;
    }

    private static BasicData getB2BBasicData() {

        BasicData basicData = new BasicData();
        String countryTmp = String.isBlank(account.PaysExploitation__c) ? account.Pays__c : account.PaysExploitation__c;
        pays = account.BillingCountryCode == 'RE' || account.BillingCountryCode == 'GP' || account.BillingCountryCode == 'MQ' ? 'FRANCE' : countryTmp;
        System.debug(pays);
        basicData.accountNumber = account.NumeroCompte__c;
        basicData.category = 2;
//        basicData.grouping = account.CategorieCompte__c;
        basicData.grouping = 'PF03';
        // basicData.businessPartnerName = account.NomCommercial__c == null ? account.Name : account.NomCommercial__c;
        basicData.businessPartnerName = account.Name;
        basicData.companyType = account.DB_Forme_Juridique_Generale__c;
        basicData.activityDescr = account.DB_Description_activite__c;
        // basicData.legalEntity = salesAreaData.LegalEntityCode__c;
        basicData.legalEntity = business_area__mdt.getInstance(pays)?.CompanyCode__c;
        basicData.codeLang = account.TECH_SAP_Language__c == null ? LANGUAGE_DEFAULT : account.TECH_SAP_Language__c;
        basicData.emailAddress = account.DB_Email_Contact__c;
        basicData.partnerRole = involvedStakeholder == null ? null : involvedStakeholder.Role__c;
        // basicData.lastname = account.NomCommercial__c;
        basicData.lastname = account.Name;
        basicData.searchTerm = String.isNotBlank(basicData.businessPartnerName) && basicData.businessPartnerName.length() >= 20 ? basicData.businessPartnerName.left(20) : basicData.businessPartnerName;

        return basicData;
    }

    private static AdditionnalData getB2BAdditionnalData() {

        AdditionnalData additionnalData = new AdditionnalData();

        // additionnalData.mainActivity = salesAreaData.BusinessLine__c;
        additionnalData.mainActivity = business_area__mdt.getInstance(pays)?.Division__c;
        additionnalData.partnerClass = PARTNER_CLASS_B2B_DEFAULT;
        additionnalData.distriChannel = B2B_DISTRIBUTION_CHANNEL;
        // additionnalData.division = salesAreaData.BusinessLine__c;
        additionnalData.division = business_area__mdt.getInstance(pays)?.Division__c;
        // additionnalData.salesOrg = salesAreaData.LegalEntityName__c;
        additionnalData.salesOrg = business_area__mdt.getInstance(pays)?.SalesOrga__c;
        // additionnalData.salesOrg = chosenEntity;
        additionnalData.codeDeGestion = account.Code_de_gestion__c;
        additionnalData.boitePostale = account.Boite_postale__c;
        additionnalData.name2 = account.Name_2__c;
        additionnalData.name3 = account.Name_3__c;

        return additionnalData;
    }

    private static AdditionnalData getB2CAdditionnalData() {

        AdditionnalData additionnalData = new AdditionnalData();

        // additionnalData.mainActivity = salesAreaData.BusinessLine__c;
        additionnalData.mainActivity = business_area__mdt.getInstance(pays)?.Division__c;
        additionnalData.partnerClass = PARTNER_CLASS_B2B_DEFAULT;
        additionnalData.distriChannel = B2B_DISTRIBUTION_CHANNEL;
        // additionnalData.division = salesAreaData.BusinessLine__c;
        additionnalData.division = business_area__mdt.getInstance(pays)?.Division__c;
        // additionnalData.salesOrg = salesAreaData.LegalEntityName__c;
        additionnalData.salesOrg = business_area__mdt.getInstance(pays)?.SalesOrga__c;
        // additionnalData.salesOrg = chosenEntity;

        return additionnalData;
    }

    private static FinancialData getB2CFinancialData() {

        FinancialData financialData = new FinancialData();

        financialData.departureCountry = business_area__mdt.getInstance(pays)?.DepartureCountry__c;
        financialData.custTaxCategory = FINANCIAL_CUST_TAX_CAT;
        financialData.custTaxClassifaction = contact.classification_fiscale_client__c;
        financialData.invoiceDate = INVOICE_DATE;
        financialData.groupingType = GROUPING_TYPE;
        financialData.invoiceGrouping = INVOICE_GROUPING;
        financialData.custPriceGroup = '02';
        financialData.custGroup1 = 'RF';
        financialData.salesDistrict = '000001';
        financialData.orderCombinationAllowed = true;
        financialData.custPriceProcedure = contact.PaysFacturation__c == 'GUADELOUPE' || contact.PaysFacturation__c == 'MARTINIQUE' || contact.PaysFacturation__c == 'REUNION' ? '01' : '01';
        financialData.currencyCode = opportunity.CurrencyIsoCode;
        // financialData.salesOrg = salesAreaData.LegalEntityName__c;
        financialData.salesOrg = business_area__mdt.getInstance(pays)?.SalesOrga__c;
        // financialData.salesOrg = chosenEntity;
//        financialData.paymentMethod = contact.ModedePaiement__c;
        financialData.paymentMethod = System.Label.Intf_Default_Payment_Methods;

        return financialData;
    }

    private static FinancialData getB2BFinancialData() {

        FinancialData financialData = new FinancialData();

        String paymentMethod = B2B_PAYMENT_METHOD;
        String paymentType = PAYMENT_TYPE;
        String tax = '';
        String taxType;
        
        if (String.isBlank(account.DB_Valeur_Taxe__c) && account.BillingCountryCode == 'LU') {
            tax = account.DB_Valeur_ID_Prefere__c;
            if (String.isNotBlank(tax)) {
                taxType = 'Registration Number (LU1)';
            }
        } else if (account.BillingCountryCode == 'FR' || account.BillingCountryCode == 'RE' || account.BillingCountryCode == 'GP' || account.BillingCountryCode == 'MQ') {
            tax = account.DB_Autre_Identifiant_National__c + '-' + account.DB_Valeur_ID_Prefere__c + '-' +  account.DB_Valeur_Taxe__c;
            taxType = 'SIREN (FR)-SIRET (FR)-Numéro de TVA intracommunautaire (FR)';
        } else if (account.DB_Adresse_Code_Pays__c == 'MC') {
            tax = account.DB_Valeur_ID_Prefere__c;
            taxType = 'Trade and Industry Register Number (MC1)';
        } Else if(account.DB_Adresse_Code_Pays__c == 'ES' || account.BillingCountryCode == 'ES' ){
            taxType = 'Espagne : numéro NIF';
            tax = account.DB_Valeur_ID_Prefere__c;
            
        }
        Else if(account.DB_Adresse_Code_Pays__c == 'PT' || account.BillingCountryCode == 'PT' )
        {
            taxType = 'Portugal : n° d\'identification fiscale';
            tax = account.DB_Valeur_ID_Prefere__c;
        }
        else {
            tax = account.DB_Valeur_Taxe__c;
            taxType = account.DB_ID_Prefere__c;
        }

        // financialData.taxType = account.DB_ID_Prefere__c;
        financialData.taxType = taxType;
//        financialData.taxNumber = account.DB_Valeur_ID_Prefere__c;
        // financialData.taxNumber = account.DB_Valeur_Taxe__c;
        financialData.taxNumber = tax;
        // financialData.salesOrg = salesAreaData.LegalEntityName__c;
        financialData.salesOrg = business_area__mdt.getInstance(pays)?.SalesOrga__c;
        // financialData.salesOrg = chosenEntity;
        financialData.currencyCode = String.isNotBlank(account.CurrencyIsoCode) ? account.CurrencyIsoCode : 'EUR';
//        financialData.condPay = 'Transer'; //TODO check With Roméo
        financialData.language = account.TECH_SAP_Language__c == null ? LANGUAGE_DEFAULT : account.TECH_SAP_Language__c;
        financialData.departureCountry = business_area__mdt.getInstance(pays)?.DepartureCountry__c;
        financialData.custTaxCategory = FINANCIAL_CUST_TAX_CAT;
        financialData.custTaxClassifaction = account.classification_fiscale_client__c;
        financialData.invoiceDate = INVOICE_DATE;
        financialData.groupingType = GROUPING_TYPE;
        financialData.invoiceGrouping = INVOICE_GROUPING;
        financialData.custPriceGroup = '02';
        financialData.orderCombinationAllowed = true;
        financialData.custPriceProcedure = account.BillingCountryCode == 'RE' || account.BillingCountryCode == 'GP' || account.BillingCountryCode == 'MQ' ? '01' : '01';
        financialData.salesDistrict = '000001';

        if (frameworkAgreement != null) {
            String fieldSuffix = opportunity.TypeContrat__c;
            System.debug('========================== Intf_BusinessPartnerSchemaBuilder getB2BFinancialData fieldSuffix: ' + fieldSuffix);

            if (String.isNotBlank(fieldSuffix)) {
                String paymentMethodField = 'ModeReglement' + fieldSuffix + '__c';
                String paymentTypeField = 'ModeFacturation' + fieldSuffix + '__c';
                paymentMethod = (String)frameworkAgreement.get(paymentMethodField) != null ? (String)frameworkAgreement.get(paymentMethodField) : paymentMethod;
                paymentType = (String)frameworkAgreement.get(paymentTypeField) != null ? (String)frameworkAgreement.get(paymentTypeField) : paymentType;
            }
        }

//        financialData.paymentMethod = paymentMethod;
        financialData.paymentMethod = System.Label.Intf_Default_Payment_Methods;
        financialData.paymentType = paymentType;

        System.debug('========================== Intf_BusinessPartnerSchemaBuilder getB2BFinancialData paymentMethod: ' + financialData.paymentMethod);
        System.debug('========================== Intf_BusinessPartnerSchemaBuilder getB2BFinancialData paymentType: ' + financialData.paymentType);

        return financialData;
    }

//    private static ContactInfo getB2BContactInfo() {
//
//        ContactInfo contactInfo = new ContactInfo();
//        contactInfo.salutation = CONTACT_SALUTATION_B2B_DEFAULT;
//
//        return contactInfo;
//    }

    private static List<Address> getB2BAddresses() {

        List<Address> addresses = new List<Address>();

        Address address = new Address();
        if (account.recordTypeId == Label.ACC_RecordTypeId_CompteSite) {
            address.address = account.Ligne1Exploitation__c;
            address.line2 = account.Ligne2Exploitation__c;
            address.line3 = account.Ligne3Exploitation__c;
            address.line4 = account.Ligne4Exploitation__c;
            address.city = account.VilleExploitation__c;
            address.zipCode = account.CodePostalExploitation__c;
            address.state = account.ProvinceExploitation__c;
            address.country = account.PaysExploitation__c == 'GUADELOUPE' || account.PaysExploitation__c == 'MARTINIQUE' || account.PaysExploitation__c == 'REUNION' ? 'FRANCE' : account.PaysExploitation__c;
        } else {
            address.address = account.Ligne1__c;
            address.line2 = account.Ligne2__c;
            address.line3 = account.Ligne3__c;
            address.line4 = account.Ligne4__c;
            address.city = account.Ville__c;
            address.zipCode = account.CodePostal__c;
            address.state = account.Province__c;
            address.country = account.PaysExploitation__c == 'MONACO' ? 'MC' : account.CodePays__c;
        }
        address.partnerFunction = PARTNER_FUNCTION_INVOICE;

        addresses.add(address);

        return addresses;
    }

    private static List<Address> getB2CAddresses() {

        List<Address> addresses = new List<Address>();

        Address addressInvoice = new Address();
        addressInvoice.address = contact.Ligne1_Facturation__c;
        addressInvoice.address2 = contact.Ligne_2_Facturation__c;
        addressInvoice.address3 = contact.Ligne_3_Facturation__c;
        addressInvoice.city = contact.Ville_Facturation__c;
        addressInvoice.zipCode = contact.Code_Postal_Facturation__c;
        addressInvoice.partnerFunction = PARTNER_FUNCTION_INVOICE;
        addressInvoice.country = contact.PaysFacturation__c == 'GUADELOUPE' || contact.PaysFacturation__c == 'MARTINIQUE' || contact.PaysFacturation__c == 'REUNION' ? 'FRANCE' : contact.PaysFacturation__c;

        addresses.add(addressInvoice);

        Address addressDelivery = new Address();
        addressDelivery.address = contact.Ligne1_Livraison__c;
        addressDelivery.address2 = contact.Ligne2_Livraison__c;
        addressDelivery.address3 = contact.Ligne3_Livraison__c;
        addressDelivery.city = contact.Ville_Livraison__c;
        addressDelivery.zipCode = contact.Code_Postal_Livraison__c;
        addressDelivery.partnerFunction = PARTNER_FUNCTION_DELIVERY;
        addressDelivery.country = contact.PaysLivraison__c == 'GUADELOUPE' || contact.PaysLivraison__c == 'MARTINIQUE' || contact.PaysLivraison__c == 'REUNION' ? 'FRANCE' : contact.PaysLivraison__c;

        addresses.add(addressDelivery);

        return addresses;
    }

    public class BasicData {
        public String accountNumber { get; set; }
        public Integer category { get; set; }
        public String grouping { get; set; }
        public String businessPartnerName { get; set; }
        public String companyType { get; set; }
        public String activityDescr { get; set; }
        public String legalEntity { get; set; }
        public String codeLang { get; set; }
        public String paymentType { get; set; }
        public String partnerRole { get; set; }
        public String phone { get; set; }
        public String mobilePhone { get; set; }
        public String emailAddress { get; set; }
        public String salutation { get; set; }
        public String lastname { get; set; }
        public String firstname { get; set; }
        public String searchTerm { get; set; }
        public String IDNationalType { get; set; }
        public String IDNAtionalValeur { get; set; }
    }

    public class AdditionnalData {
        public String mainActivity { get; set; }
        public String partnerClass { get; set; }
        public String salesOrg { get; set; }
        public String distriChannel { get; set; }
        public String division { get; set; }
        public String codeDeGestion { get; set; }
        public String boitePostale { get; set; }
        public String name2 { get; set; }
        public String name3 { get; set; }
    }

    public class ContactInfo {
        public String salutation { get; set; }
        public String contactType { get; set; }
        public String grouping { get; set; }
        public String language { get; set; }
        public String lastName { get; set; }
        public String firstName { get; set; }
        public String salesforceId { get; set; }

        public ContactInfo(Contact contact) {
            this.salutation = contact.salutation;
            this.contactType = '1';
            this.grouping = '0001';
            this.language = String.isBlank(contact.TECH_SAP_Language__c) ? LANGUAGE_DEFAULT : contact.TECH_SAP_Language__c;
            this.lastName = contact.LastName;
            this.firstName = contact.FirstName;
            this.salesforceId = contact.Id;
        }
    }

    public class FinancialData {

        public String taxType { get; set; }
        public String taxNumber { get; set; }
        public String currencyCode { get; set; }
        public String condPay { get; set; }
        public String paymentType { get; set; }
        public String paymentMethod { get; set; }
        public String language { get; set; }
        public String departureCountry { get; set; }
        public String custTaxCategory { get; set; }
        public String custTaxClassifaction { get; set; }
        public String custPriceProcedure { get; set; }
        public String custPriceGroup { get; set; }
        public Boolean orderCombinationAllowed { get; set; }
        public String custGroup1 { get; set; }
        public String salesDistrict { get; set; }
        public String salesOrg { get; set; }
        public String invoiceDate { get; set; }
        public String groupingType { get; set; }
        public String invoiceGrouping { get; set; }
    }

    public class Address {

        public String partnerFunction { get; set; }
        public String city { get; set; }
        public String zipCode { get; set; }
        public String address { get; set; }
        public String address2 { get; set; }
        public String address3 { get; set; }
        public String country { get; set; }
        public String line2 { get; set; }
        public String line3 { get; set; }
        public String line4 { get; set; }
        public String state { get; set; }
    }

    public class ContactSAP {

        public ContactInfo contactInfo { get; set; }
        public ContactRel contactRel { get; set; }
    }

    public class ContactRel {
        public Integer relNumber { get; set; }
        public String contactSapId { get; set; }
        public String startDate { get; set; }
        public String endDate { get; set; }
        public String relCat { get; set ; }
        public String contactFunction { get; set; }
        public String contactService { get; set ;}
        public String phone { get; set; }
        public String mobilePhone { get; set; }
        public String fax { get; set; }
        public String email { get; set; }

        public ContactRel(Contact contact, Integer relNumber, String relCategory) {

            this.relNumber = relNumber;
            this.contactSapId = contact.SAP_ID__c;
            this.startDate = Datetime.now().format('dd/MM/YYYY');
            this.endDate = '31/12/9999';
//            this.relCat = 'Livré,Exploitant,Commerce';
            this.relCat = relCategory;
            this.contactFunction = contact.Fonction__c;
            this.contactService = contact.ServiceDepartement__c;
            this.phone = contact.Telephone_fixe__c;
            this.mobilePhone = contact.MobilePhone;
            this.fax = contact.Fax;
            this.email = contact.Email;
        }
    }

    private static Boolean mustSendCompteS(Account compteC, Account compteS) {
        if (compteC == null || compteS == null) {
            return false;
        }

        // Le Compte_S est envoyé uniquement s'il n'a pas encore de SAP ID.
        if (String.isNotBlank(compteS.Tech_SAP_Id__c)) {
            return false;
        }

        String dunsCompteC = normalizeDuns(compteC.DB_DUNS_Number__c);
        String dunsCompteS = normalizeDuns(compteS.DUNS_SITE__c);

        // Si un des deux DUNS est vide, on ne peut pas dédupliquer : on envoie le Compte_S.
        if (String.isBlank(dunsCompteC) || String.isBlank(dunsCompteS)) {
            return true;
        }

        return dunsCompteC != dunsCompteS;
    }

    private static String normalizeDuns(String duns) {
        return String.isBlank(duns) ? null : duns.trim();
    }
}