@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP Monitor: Prüfergebnis'
@UI.headerInfo: { typeName: 'Prüfergebnis',
                 typeNamePlural: 'Prüfergebnisse',
                 title: { type: #STANDARD, value: 'CheckId' },
                 description: { value: 'TableName' } }
define view entity ZC_TDP_MonCheck
  as select from    ztdp_chk as chk
    left outer join ztdp_tab as tab on tab.tabname = chk.tabname
{
      @UI.facet: [ { id: 'Result', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Ergebnis', position: 10 } ]
      @UI.lineItem: [ { position: 10 } ]
      @UI.identification: [ { position: 10 } ]
      @UI.selectionField: [ { position: 10 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_TableVH', element: 'TableName' } } ]
      @EndUserText.label: 'Tabelle'
  key chk.tabname        as TableName,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @UI.selectionField: [ { position: 20 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_CheckVH', element: 'CheckId' } } ]
      @EndUserText.label: 'Prüfung'
  key chk.check_id       as CheckId,
      @UI.hidden: true
      chk.criticality    as Criticality,
      @UI.lineItem: [ { position: 30, criticality: 'Criticality' } ]
      @UI.identification: [ { position: 30, criticality: 'Criticality' } ]
      @EndUserText.label: 'Ergebnis'
      chk.message_text   as MessageText,
      @UI.lineItem: [ { position: 40 } ]
      @UI.identification: [ { position: 40 } ]
      @EndUserText.label: 'Messwert'
      chk.measured_value as MeasuredValue,
      @UI.lineItem: [ { position: 50 } ]
      @UI.identification: [ { position: 50 } ]
      @EndUserText.label: 'Schwellwert'
      chk.threshold      as Threshold,
      @UI.lineItem: [ { position: 60 } ]
      @UI.identification: [ { position: 60 } ]
      @EndUserText.label: 'Geprüft am'
      chk.checked_at     as CheckedAt,
      @UI.identification: [ { position: 70 } ]
      @UI.selectionField: [ { position: 30 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_GroupVH', element: 'GroupId' } } ]
      @EndUserText.label: 'Konsistenzgruppe'
      tab.group_id       as GroupId
}
