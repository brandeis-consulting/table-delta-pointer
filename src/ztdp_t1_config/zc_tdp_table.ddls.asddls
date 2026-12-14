@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Überwachte Tabelle'
@UI.headerInfo: { typeName: 'Überwachte Tabelle',
                 typeNamePlural: 'Überwachte Tabellen',
                 title: { type: #STANDARD, value: 'TableName' },
                 description: { value: 'GroupId' } }
define root view entity ZC_TDP_Table
  provider contract transactional_query
  as projection on ZR_TDP_Table
  association [0..*] to ZC_TDP_Artifact as _Artifact on _Artifact.TableName = $projection.TableName
{
      @UI.facet: [ { id: 'General', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Einstellungen', position: 10 },
                   { id: 'Fields', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Felder', position: 20, targetElement: '_Field' },
                   { id: 'Artifacts', purpose: #STANDARD, type: #LINEITEM_REFERENCE,
                     label: 'Generierte Objekte', position: 30, targetElement: '_Artifact' } ]
      @UI.lineItem: [ { position: 10 },
                      { type: #FOR_ACTION, dataAction: 'generateObjects', label: 'Generieren' },
                      { type: #FOR_ACTION, dataAction: 'activateCapture', label: 'Aktivieren' },
                      { type: #FOR_ACTION, dataAction: 'deactivateCapture', label: 'Deaktivieren' },
                      { type: #FOR_ACTION, dataAction: 'checkNow', label: 'Prüfen' } ]
      @UI.identification: [ { position: 10 },
                            { type: #FOR_ACTION, dataAction: 'generateObjects', label: 'Generieren' },
                            { type: #FOR_ACTION, dataAction: 'activateCapture', label: 'Aktivieren' },
                            { type: #FOR_ACTION, dataAction: 'deactivateCapture', label: 'Deaktivieren' },
                            { type: #FOR_ACTION, dataAction: 'checkNow', label: 'Prüfen' } ]
      @UI.selectionField: [ { position: 10 } ]
      @EndUserText.label: 'Tabelle'
  key TableName,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @UI.selectionField: [ { position: 20 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_GroupVH', element: 'GroupId' } } ]
      @EndUserText.label: 'Konsistenzgruppe'
      GroupId,
      @UI.lineItem: [ { position: 30 } ]
      @UI.identification: [ { position: 30 } ]
      @EndUserText.label: 'Namensstamm'
      NameStem,
      @UI.lineItem: [ { position: 40 } ]
      @UI.identification: [ { position: 40 } ]
      @UI.selectionField: [ { position: 40 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_LevelVH', element: 'TdpLevel' } } ]
      @EndUserText.label: 'Stufe'
      TdpLevel,
      @UI.lineItem: [ { position: 50, criticality: 'StatusCriticality' } ]
      @UI.identification: [ { position: 50, criticality: 'StatusCriticality' } ]
      @UI.selectionField: [ { position: 30 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_StatusVH', element: 'Status' } } ]
      @EndUserText.label: 'Status'
      _Status.Status      as Status,
      @UI.hidden: true
      _Status.Criticality as StatusCriticality,
      @UI.lineItem: [ { position: 60 } ]
      @UI.identification: [ { position: 60 } ]
      @EndUserText.label: 'Statustext'
      _Status.StatusText  as StatusText,
      @UI.identification: [ { position: 70 } ]
      @EndUserText.label: 'Delta-Pointer-Tabelle führen'
      KeepDpt,
      @UI.identification: [ { position: 80 } ]
      @EndUserText.label: 'Haltefrist Historie (Tage)'
      RetentionHistory,
      @UI.identification: [ { position: 90 } ]
      @EndUserText.label: 'Haltefrist gelöschte Schlüssel (Tage)'
      RetentionDeleted,
      @UI.identification: [ { position: 100 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_TriggerTypeVH', element: 'TriggerType' } } ]
      @EndUserText.label: 'Triggerart'
      TriggerType,
      @UI.identification: [ { position: 110 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_ErrorModeVH', element: 'ErrorMode' } } ]
      @EndUserText.label: 'Fehlerverhalten'
      ErrorMode,
      @UI.identification: [ { position: 140 } ]
      @EndUserText.label: 'Schwellwert Rückstand (Logsätze)'
      ThresholdBacklog,
      @UI.identification: [ { position: 150 } ]
      @EndUserText.label: 'Schwellwert Logalter (Minuten)'
      ThresholdLogAge,
      CreatedBy,
      CreatedAt,
      LastChangedBy,
      LastChangedAt,
      LocalLastChangedAt,
      _Field : redirected to composition child ZC_TDP_Field,
      _Artifact
}
