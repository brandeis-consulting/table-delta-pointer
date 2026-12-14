@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP Monitor: Tabellenstatus'
@UI.headerInfo: { typeName: 'Tabellenstatus',
                 typeNamePlural: 'Tabellenstatus',
                 title: { type: #STANDARD, value: 'TableName' },
                 description: { value: 'StatusText' } }
define root view entity ZC_TDP_MonTable
  provider contract transactional_query
  as projection on ZR_TDP_MonTable
  association [0..*] to ZC_TDP_MonCheck    as _Check    on _Check.TableName = $projection.TableName
  association [0..*] to ZC_TDP_MonRunTable as _Run      on _Run.TableName = $projection.TableName
  association [0..*] to ZC_TDP_Artifact    as _Artifact on _Artifact.TableName = $projection.TableName
{
      @UI.facet: [ { id: 'Status', purpose: #STANDARD, type: #FIELDGROUP_REFERENCE,
                     targetQualifier: 'Status', label: 'Status', position: 10 },
                   { id: 'Transfer', purpose: #STANDARD, type: #FIELDGROUP_REFERENCE,
                     targetQualifier: 'Transfer', label: 'Übertragung und Batch-Stände', position: 20 },
                   { id: 'Counters', purpose: #STANDARD, type: #FIELDGROUP_REFERENCE,
                     targetQualifier: 'Counters', label: 'Zähler', position: 30 },
                   { id: 'Cleanup', purpose: #STANDARD, type: #FIELDGROUP_REFERENCE,
                     targetQualifier: 'Cleanup', label: 'Cleanup und Prüfung', position: 40 },
                   { id: 'Checks', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Prüfergebnisse', position: 50, targetElement: '_Check' },
                   { id: 'Runs', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Läufe', position: 60, targetElement: '_Run' },
                   { id: 'Artifacts', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Generierte Objekte', position: 70, targetElement: '_Artifact' } ]
      @UI.lineItem: [ { position: 10 },
                      { type: #FOR_ACTION, dataAction: 'checkNow', label: 'Prüfen' } ]
      @UI.identification: [ { type: #FOR_ACTION, dataAction: 'checkNow', label: 'Prüfen' } ]
      @UI.selectionField: [ { position: 10 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_TableVH', element: 'TableName' } } ]
      @EndUserText.label: 'Tabelle'
  key TableName,
      @UI.lineItem: [ { position: 20 } ]
      @UI.selectionField: [ { position: 20 } ]
      @UI.fieldGroup: [ { qualifier: 'Status', position: 10 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_GroupVH', element: 'GroupId' } } ]
      @EndUserText.label: 'Konsistenzgruppe'
      GroupId,
      @UI.lineItem: [ { position: 30 } ]
      @UI.selectionField: [ { position: 40 } ]
      @UI.fieldGroup: [ { qualifier: 'Status', position: 20 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_LevelVH', element: 'TdpLevel' } } ]
      @ObjectModel.text.element: [ 'TdpLevelName' ]
      @EndUserText.label: 'Stufe'
      TdpLevel,
      @UI.hidden: true
      TdpLevelName,
      @UI.lineItem: [ { position: 40, criticality: 'Criticality' } ]
      @UI.selectionField: [ { position: 30 } ]
      @UI.fieldGroup: [ { qualifier: 'Status', position: 30, criticality: 'Criticality' } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_StatusVH', element: 'Status' } } ]
      @ObjectModel.text.element: [ 'StatusName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Status'
      Status,
      @UI.hidden: true
      StatusName,
      @UI.hidden: true
      Criticality,
      @UI.lineItem: [ { position: 50 } ]
      @UI.fieldGroup: [ { qualifier: 'Status', position: 40 } ]
      @EndUserText.label: 'Statustext'
      StatusText,
      @UI.fieldGroup: [ { qualifier: 'Status', position: 50 } ]
      @EndUserText.label: 'Aktiviert am'
      ActivatedAt,
      @UI.fieldGroup: [ { qualifier: 'Status', position: 60 } ]
      @EndUserText.label: 'Aktiviert von'
      ActivatedBy,
      @UI.lineItem: [ { position: 60 } ]
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 10 } ]
      @EndUserText.label: 'Letzte Übertragung'
      LastTransferAt,
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 20 } ]
      @EndUserText.label: 'Dauer der Übertragung (ms)'
      LastTransferMs,
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 30 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_ResultVH', element: 'RunResult' } } ]
      @ObjectModel.text.element: [ 'LastTransferResultName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Ergebnis der Übertragung'
      LastTransferResult,
      @UI.hidden: true
      LastTransferResultName,
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 40 } ]
      @EndUserText.label: 'Letzter Batch der Gruppe'
      LastBatch,
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 50 } ]
      @EndUserText.label: 'Batch bei Aktivierung'
      InitBatch,
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 60 } ]
      @EndUserText.label: 'Ältester lesbarer Batch der Historie'
      MinBatch,
      @UI.fieldGroup: [ { qualifier: 'Transfer', position: 70 } ]
      @EndUserText.label: 'Ältester lesbarer Batch seit'
      MinBatchAt,
      @UI.lineItem: [ { position: 70 } ]
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 10 } ]
      @EndUserText.label: 'Sätze im Log (Rückstand)'
      LogRows,
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 20 } ]
      @EndUserText.label: 'Ältester Logsatz'
      LogOldestAt,
      @UI.lineItem: [ { position: 80 } ]
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 30 } ]
      @EndUserText.label: 'Sätze in der DPT'
      DptRows,
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 40 } ]
      @EndUserText.label: 'davon gelöscht'
      DptDeleted,
      @UI.lineItem: [ { position: 90 } ]
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 50 } ]
      @EndUserText.label: 'Sätze in der Historie'
      HistoryRows,
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 60 } ]
      @EndUserText.label: 'Logsätze je Tag (Mittel 7 Tage)'
      ChangesPerDay,
      @UI.fieldGroup: [ { qualifier: 'Counters', position: 70 } ]
      @EndUserText.label: 'Gezählt am'
      CountedAt,
      @UI.fieldGroup: [ { qualifier: 'Cleanup', position: 10 } ]
      @EndUserText.label: 'Letzter Cleanup'
      LastCleanupAt,
      @UI.fieldGroup: [ { qualifier: 'Cleanup', position: 20 } ]
      @EndUserText.label: 'Beim Cleanup gelöschte Sätze'
      LastCleanupDeleted,
      @UI.fieldGroup: [ { qualifier: 'Cleanup', position: 30 } ]
      @EndUserText.label: 'Letzte Trigger-Prüfung'
      LastTriggerCheckAt,
      @UI.fieldGroup: [ { qualifier: 'Cleanup', position: 40 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_ResultVH', element: 'RunResult' } } ]
      @ObjectModel.text.element: [ 'LastTriggerCheckResultName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Ergebnis der Trigger-Prüfung'
      LastTriggerCheckResult,
      @UI.hidden: true
      LastTriggerCheckResultName,
      _Check,
      _Run,
      _Artifact
}
