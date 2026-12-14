@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Wertehilfe Stufe'
@ObjectModel.dataCategory: #VALUE_HELP
@ObjectModel.resultSet.sizeCategory: #XS
// Festwerte der Domäne mit dem Text in der Anmeldesprache; fehlt die Übersetzung, der deutsche Text.
// Gelesen über die freigegebenen Views aus Tier 2, damit es in jeder Softwarekomponente funktioniert.
define view entity ZI_TDP_LevelVH
  as select from    ZI_TDP_DomainValue( p_domain_name: 'ZTDP_LEVEL' )     as val
    left outer join ZI_TDP_DomainValueText( p_domain_name: 'ZTDP_LEVEL' ) as txt
      on  txt.value_low = val.value_low
      and txt.language  = $session.system_language
    left outer join ZI_TDP_DomainValueText( p_domain_name: 'ZTDP_LEVEL' ) as txt_de
      on  txt_de.value_low = val.value_low
      and txt_de.language  = 'D'
{
      @ObjectModel.text.element: [ 'TdpLevelName' ]
      @UI.textArrangement: #TEXT_LAST
      @EndUserText.label: 'Stufe'
  key cast( left( val.value_low, 1 ) as ztdp_level preserving type ) as TdpLevel,
      @Semantics.text: true
      @EndUserText.label: 'Bezeichnung'
      coalesce( txt.text, txt_de.text )                              as TdpLevelName
}
