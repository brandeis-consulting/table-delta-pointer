@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Wertehilfe Status'
@ObjectModel.dataCategory: #VALUE_HELP
@ObjectModel.resultSet.sizeCategory: #XS
// Festwerte der Domäne mit dem Text in der Anmeldesprache; fehlt die Übersetzung, der deutsche Text.
// Gelesen über die freigegebenen Views aus Tier 2, damit es in jeder Softwarekomponente funktioniert.
define view entity ZI_TDP_StatusVH
  as select from    ZI_TDP_DomainValue( p_domain_name: 'ZTDP_STATUS' )     as val
    left outer join ZI_TDP_DomainValueText( p_domain_name: 'ZTDP_STATUS' ) as txt
      on  txt.value_low = val.value_low
      and txt.language  = $session.system_language
    left outer join ZI_TDP_DomainValueText( p_domain_name: 'ZTDP_STATUS' ) as txt_de
      on  txt_de.value_low = val.value_low
      and txt_de.language  = 'D'
{
      @ObjectModel.text.element: [ 'StatusName' ]
      @UI.textArrangement: #TEXT_ONLY
      @EndUserText.label: 'Status'
  key cast( left( val.value_low, 1 ) as ztdp_status preserving type ) as Status,
      @Semantics.text: true
      @EndUserText.label: 'Bezeichnung'
      coalesce( txt.text, txt_de.text )                               as StatusName
}
