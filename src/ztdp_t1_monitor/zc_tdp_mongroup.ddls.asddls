@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP Monitor: Stand der Konsistenzgruppe'
@UI.headerInfo: { typeName: 'Konsistenzgruppe',
                 typeNamePlural: 'Konsistenzgruppen',
                 title: { type: #STANDARD, value: 'GroupId' },
                 description: { value: 'Description' } }
define view entity ZC_TDP_MonGroup
  as select from    ztdp_grp as grp
    left outer join ztdp_ctl as ctl on ctl.group_id = grp.group_id
  association [0..*] to ZC_TDP_MonTable as _Table on _Table.GroupId = $projection.GroupId
  association [0..*] to ZC_TDP_MonRun   as _Run   on _Run.GroupId = $projection.GroupId
{
      @UI.facet: [ { id: 'Group', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Gruppe', position: 10 },
                   { id: 'Tables', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Tabellen', position: 20, targetElement: '_Table' },
                   { id: 'Runs', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Läufe', position: 30, targetElement: '_Run' } ]
      @UI.lineItem: [ { position: 10 } ]
      @UI.identification: [ { position: 10 } ]
      @UI.selectionField: [ { position: 10 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_GroupVH', element: 'GroupId' } } ]
      @EndUserText.label: 'Konsistenzgruppe'
  key grp.group_id     as GroupId,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @EndUserText.label: 'Beschreibung'
      grp.description  as Description,
      @UI.lineItem: [ { position: 30 } ]
      @UI.identification: [ { position: 30 } ]
      @EndUserText.label: 'Aktiv'
      grp.active       as IsActive,
      @UI.lineItem: [ { position: 40 } ]
      @UI.identification: [ { position: 40 } ]
      @EndUserText.label: 'Takt der Übertragung (Minuten)'
      grp.interval_min as IntervalMin,
      @UI.lineItem: [ { position: 50 } ]
      @UI.identification: [ { position: 50 } ]
      @EndUserText.label: 'Letzter Batch'
      ctl.last_batch   as LastBatch,
      @UI.lineItem: [ { position: 60 } ]
      @UI.identification: [ { position: 60 } ]
      @EndUserText.label: 'Letzter Lauf mit Batch'
      ctl.last_run_at  as LastRunAt,
      _Table,
      _Run
}
