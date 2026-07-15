/**
 * Created by Michael on 04-03-24.
 */

trigger Intf_WorkOrderTrigger on WorkOrder (after insert, after update) {
Bypass__c bypassSetting = Bypass__c.getInstance(UserInfo.getUserId());
    System.debug('Test yecard ext');
    if(bypassSetting.BypassAllTriggers__c==false)
    {
    System.debug('Test yecard int');
       new Intf_Framework_Triggers()
            .bind(Intf_Framework_Triggers.Evt.afterinsert, new Intf_WorkOrderTriggerHandler.sendWorkOrderToSAP())
            .bind(Intf_Framework_Triggers.Evt.afterupdate, new Intf_WorkOrderTriggerHandler.sendWorkOrderToSAP())
            .manage();   
    }
  
}