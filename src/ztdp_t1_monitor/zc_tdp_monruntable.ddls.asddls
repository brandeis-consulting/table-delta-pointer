@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP Monitor: Lauf je Tabelle'
@UI.headerInfo: { typeName: 'Lauf je Tabelle',
                 typeNamePlural: 'Läufe je Tabelle',
                 title: { type: #STANDARD, value: 'TableName' },
                 description: { value: 'RunTypeName' } }
@UI.presentationVariant: [ { sortOrder: [ { by: 'StartedAt', direction: #DESC } ],
                            visualizations: [ { type: #AS_LINEITEM } ] } ]
define view entity ZC_TDP_MonRunTable
  as select from ztdp_run_t as pos
    inner join   ztdp_run   as run on run.run_id = pos.run_id
    left outer join ZI_TDP_RunTypeVH as type_text   on type_text.RunType = run.run_type
    left outer join ZI_TDP_ResultVH  as result_text on result_text.RunResult = run.run_result
{
      @UI.facet: [ { id: 'Run', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Lauf', position: 10 } ]
      @UI.hidden: true
  key pos.run_id       as RunId,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @UI.selectionField: [ { position: 10 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_TableVH', element: 'TableName' } } ]
      @EndUserText.label: 'Tabelle'
  key pos.tabname      as TableName,
      @UI.lineItem: [ { position: 10 } ]
      @UI.identification: [ { position: 10 } ]
      @EndUserText.label: 'Gestartet am'
      run.started_at   as StartedAt,
      @UI.lineItem: [ { position: 30 } ]
      @UI.identification: [ { position: 30 } ]
      @UI.selectionField: [ { position: 20 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_RunTypeVH', element: 'RunType' } } ]
      @ObjectModel.text.element: [ 'RunTypeName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Laufart'
      run.run_type     as RunType,
      @UI.hidden: true
      type_text.RunTypeName,
      @UI.lineItem: [ { position: 40, criticality: 'ResultCriticality' } ]
      @UI.identification: [ { position: 40, criticality: 'ResultCriticality' } ]
      @UI.selectionField: [ { position: 30 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_ResultVH', element: 'RunResult' } } ]
      @ObjectModel.text.element: [ 'RunResultName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Ergebnis'
      run.run_result   as RunResult,
      @UI.hidden: true
      result_text.RunResultName,
      @UI.hidden: true
      case run.run_result when 'S' then 3 when 'W' then 2 when 'E' then 1 else 0 end as ResultCriticality,
      @UI.lineItem: [ { position: 50 } ]
      @UI.identification: [ { position: 50 } ]
      @EndUserText.label: 'Batch'
      run.batch_no     as BatchNo,
      @UI.lineItem: [ { position: 60 } ]
      @UI.identification: [ { position: 60 } ]
      @EndUserText.label: 'Logsätze'
      pos.log_rows     as LogRows,
      @UI.lineItem: [ { position: 70 } ]
      @UI.identification: [ { position: 70 } ]
      @EndUserText.label: 'Angelegt (N)'
      pos.cnt_n        as CountNew,
      @UI.lineItem: [ { position: 80 } ]
      @UI.identification: [ { position: 80 } ]
      @EndUserText.label: 'Geändert (C, A)'
      pos.cnt_c        as CountChanged,
      @UI.lineItem: [ { position: 90 } ]
      @UI.identification: [ { position: 90 } ]
      @EndUserText.label: 'Gelöscht (D)'
      pos.cnt_d        as CountDeleted,
      @UI.identification: [ { position: 100 } ]
      @EndUserText.label: 'Sätze in die DPT'
      pos.dpt_rows     as DptRows,
      @UI.identification: [ { position: 110 } ]
      @EndUserText.label: 'Sätze in die Historie'
      pos.his_rows     as HistoryRows,
      @UI.lineItem: [ { position: 120 } ]
      @UI.identification: [ { position: 120 } ]
      @EndUserText.label: 'Bereinigte Sätze'
      pos.deleted_rows as DeletedRows,
      @UI.identification: [ { position: 130 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_GroupVH', element: 'GroupId' } } ]
      @EndUserText.label: 'Konsistenzgruppe'
      run.group_id     as GroupId,
      @UI.identification: [ { position: 140 } ]
      @EndUserText.label: 'Dauer des Laufs (ms)'
      run.duration_ms  as DurationMs,
      @UI.identification: [ { position: 150 } ]
      @EndUserText.label: 'Meldung'
      run.message_text as MessageText,
      @UI.identification: [ { position: 160 } ]
      @EndUserText.label: 'Gestartet von'
      run.started_by   as StartedBy
}
