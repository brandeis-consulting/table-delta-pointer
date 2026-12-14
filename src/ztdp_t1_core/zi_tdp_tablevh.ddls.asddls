@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Wertehilfe überwachte Tabelle'
@ObjectModel.dataCategory: #VALUE_HELP
@Search.searchable: true
// Die Tabellen, die in den Einstellungen stehen; für die Filter der Listen
define view entity ZI_TDP_TableVH
  as select from ztdp_tab
{
      @Search.defaultSearchElement: true
      @EndUserText.label: 'Tabelle'
  key tabname   as TableName,
      @Search.defaultSearchElement: true
      @EndUserText.label: 'Konsistenzgruppe'
      group_id  as GroupId,
      @EndUserText.label: 'Stufe'
      tdp_level as TdpLevel
}
