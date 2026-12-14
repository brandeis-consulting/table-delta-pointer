@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Festwerte der eigenen Domänen'
@ObjectModel.usageType: { serviceQuality: #A, sizeCategory: #S, dataClass: #META }
// Tier 2: liest die Festwerte einer Domäne aus dem Dictionary, beschränkt auf die Domänen des
// Table Delta Pointer. Mit C1 freigegeben, damit die Wertehilfen in ABAP Cloud sie lesen können,
// gleich in welcher Softwarekomponente das Projekt installiert ist.
define view entity ZI_TDP_DomainValue
  with parameters
    p_domain_name : abap.char(30)
  as select from dd07l
{
  key domname    as domain_name,
  key valpos     as value_position,
      domvalue_l as value_low,
      domvalue_h as value_high
}
where
      domname  =    $parameters.p_domain_name
  and domname  like 'ZTDP%'
  and as4local =    'A'
  and as4vers  =    '0000'
