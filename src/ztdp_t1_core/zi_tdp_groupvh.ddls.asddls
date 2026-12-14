@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Wertehilfe Konsistenzgruppe'
@ObjectModel.dataCategory: #VALUE_HELP
@Search.searchable: true
define view entity ZI_TDP_GroupVH
  as select from ztdp_grp
{
      @ObjectModel.text.element: [ 'Description' ]
      @Search.defaultSearchElement: true
      @EndUserText.label: 'Konsistenzgruppe'
  key group_id    as GroupId,
      @Semantics.text: true
      @Search.defaultSearchElement: true
      @Search.fuzzinessThreshold: 0.8
      @EndUserText.label: 'Beschreibung'
      description as Description,
      @EndUserText.label: 'Aktiv'
      active      as IsActive
}
