@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Generierte Objekte'
@UI.headerInfo: { typeName: 'Generiertes Objekt',
                 typeNamePlural: 'Generierte Objekte',
                 title: { type: #STANDARD, value: 'ObjectName' },
                 description: { value: 'ArtifactKindName' } }
@UI.presentationVariant: [ { sortOrder: [ { by: 'TableName', direction: #ASC },
                                          { by: 'SortOrder', direction: #ASC } ],
                            visualizations: [ { type: #AS_LINEITEM } ] } ]
// Gemeinsame Liste für die Pflege der Einstellungen und den Monitor.
// Link und Vorhandensein berechnet ZCL_TDP_ADT_LINK beim Lesen.
define root view entity ZC_TDP_Artifact
  provider contract transactional_query
  as projection on ZR_TDP_Artifact
{
      @UI.facet: [ { id: 'Object', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE,
                     label: 'Objekt', position: 10 } ]
      @UI.lineItem: [ { position: 10 } ]
      @UI.identification: [ { position: 10 } ]
      @UI.selectionField: [ { position: 10 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_TableVH', element: 'TableName' } } ]
      @EndUserText.label: 'Tabelle'
  key TableName,
      @UI.lineItem: [ { position: 20 } ]
      @UI.identification: [ { position: 20 } ]
      @UI.selectionField: [ { position: 20 } ]
      @Consumption.valueHelpDefinition: [ { entity: { name: 'ZI_TDP_ArtifactVH', element: 'ArtifactKind' } } ]
      @ObjectModel.text.element: [ 'ArtifactKindName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Art'
  key ArtifactKind,
      @UI.hidden: true
      ArtifactKindName,
      @UI.hidden: true
      SortOrder,
      @UI.lineItem: [ { position: 30, type: #WITH_URL, url: 'AdtUrl', criticality: 'ExistsCriticality' } ]
      @UI.identification: [ { position: 30, type: #WITH_URL, url: 'AdtUrl', criticality: 'ExistsCriticality' } ]
      @EndUserText.label: 'Objekt (öffnet in ADT)'
      ObjectName,
      @UI.lineItem: [ { position: 40 } ]
      @UI.identification: [ { position: 40 } ]
      @EndUserText.label: 'Objektart'
      ObjectType,
      @UI.hidden: true
      AdtPath,
      @UI.hidden: true
      @EndUserText.label: 'Konsistenzgruppe'
      GroupId,
      @UI.lineItem: [ { position: 50 } ]
      @UI.identification: [ { position: 50 } ]
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_TDP_ADT_LINK'
      @EndUserText.label: 'Vorhanden'
      virtual ObjectExists      : abap_boolean,
      @UI.hidden: true
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_TDP_ADT_LINK'
      virtual ExistsCriticality : abap.int1,
      @UI.identification: [ { position: 60 } ]
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_TDP_ADT_LINK'
      @EndUserText.label: 'Link in die ADT'
      virtual AdtUrl            : abap.char(255)
}
