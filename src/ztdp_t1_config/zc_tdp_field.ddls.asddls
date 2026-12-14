@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Feld einer überwachten Tabelle'
@UI.headerInfo: { typeName: 'Feld',
                 typeNamePlural: 'Felder',
                 title: { type: #STANDARD, value: 'FieldName' } }
@UI.presentationVariant: [ { sortOrder: [ { by: 'FieldPosition', direction: #ASC } ] } ]
define view entity ZC_TDP_Field
  as projection on ZR_TDP_Field
{
      @UI.facet: [ { id: 'General', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Feld', position: 10 } ]
      @UI.hidden: true
  key TableName,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @EndUserText.label: 'Feld'
  key FieldName,
      @UI.lineItem: [ { position: 10 } ]
      @UI.identification: [ { position: 10 } ]
      @EndUserText.label: 'Position'
      FieldPosition,
      @UI.lineItem: [ { position: 30 } ]
      @UI.identification: [ { position: 30 } ]
      @EndUserText.label: 'Schlüsselfeld'
      IsKey,
      @UI.lineItem: [ { position: 40 } ]
      @UI.identification: [ { position: 40 } ]
      @EndUserText.label: 'Übertragen'
      IsTransferred,
      @UI.lineItem: [ { position: 50 } ]
      @UI.identification: [ { position: 50 } ]
      @EndUserText.label: 'Änderungsrelevant'
      IsRelevant,
      LocalLastChangedAt,
      _Table : redirected to parent ZC_TDP_Table
}
