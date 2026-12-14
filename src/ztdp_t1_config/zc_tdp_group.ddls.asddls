@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Konsistenzgruppe'
@UI.headerInfo: { typeName: 'Konsistenzgruppe',
                 typeNamePlural: 'Konsistenzgruppen',
                 title: { type: #STANDARD, value: 'GroupId' },
                 description: { value: 'Description' } }
define root view entity ZC_TDP_Group
  provider contract transactional_query
  as projection on ZR_TDP_Group
{
      @UI.facet: [ { id: 'General', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Einstellungen', position: 10 } ]
      @UI.lineItem: [ { position: 10 } ]
      @UI.identification: [ { position: 10 } ]
      @UI.selectionField: [ { position: 10 } ]
      @EndUserText.label: 'Konsistenzgruppe'
  key GroupId,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @EndUserText.label: 'Beschreibung'
      Description,
      @UI.lineItem: [ { position: 30 } ]
      @UI.identification: [ { position: 30 } ]
      @EndUserText.label: 'Takt Übertragung (Minuten)'
      IntervalMin,
      @UI.lineItem: [ { position: 40 } ]
      @UI.identification: [ { position: 40 } ]
      @EndUserText.label: 'Maximale Logsätze je Lauf'
      MaxLogRows,
      @UI.lineItem: [ { position: 50 } ]
      @UI.identification: [ { position: 50 } ]
      @EndUserText.label: 'Aktiv'
      IsActive,
      CreatedBy,
      CreatedAt,
      LastChangedBy,
      LastChangedAt,
      LocalLastChangedAt
}
