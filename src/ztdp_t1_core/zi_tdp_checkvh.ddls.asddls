@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Wertehilfe Prüfung'
@ObjectModel.dataCategory: #VALUE_HELP
@ObjectModel.resultSet.sizeCategory: #XS
// Die Prüfungen, zu denen es ein Ergebnis gibt; die Kennungen haben keinen eigenen Text
define view entity ZI_TDP_CheckVH
  as select distinct from ztdp_chk
{
      @EndUserText.label: 'Prüfung'
  key check_id as CheckId
}
