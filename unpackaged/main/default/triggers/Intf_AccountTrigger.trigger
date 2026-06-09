trigger Intf_AccountTrigger on Account (after update) {
    if(Update_Trigger_activation__mdt.getInstance('BP_trigger').active__c == true){
        new Intf_Framework_Triggers()
            .bind(Intf_Framework_Triggers.Evt.afterupdate, new Intf_AccountTriggerHandler.sendLikendBPsToSAP())
            .manage();
    }
}