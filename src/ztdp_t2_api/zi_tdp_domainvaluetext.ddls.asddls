@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Texte der Festwerte eigener Domänen'
@ObjectModel.usageType: { serviceQuality: #A, sizeCategory: #S, dataClass: #META }
// Tier 2: Texte zu ZI_TDP_DomainValue in allen gepflegten Sprachen, beschränkt auf die Domänen
// des Table Delta Pointer. Mit C1 freigegeben, damit die Wertehilfen in ABAP Cloud sie lesen können.
define view entity ZI_TDP_DomainValueText
  with parameters
    p_domain_name : abap.char(30)
  as select from dd07t
{
  key domname    as domain_name,
  key valpos     as value_position,
      @Semantics.language: true
  key ddlanguage as language,
      domvalue_l as value_low,
      @Semantics.text: true
      ddtext     as text
}
where
      domname  =    $parameters.p_domain_name
  and domname  like 'ZTDP%'
  and as4local =    'A'
  and as4vers  =    '0000'
