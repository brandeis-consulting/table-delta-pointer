@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Feld einer überwachten Tabelle'
define view entity ZR_TDP_Field
  as select from ztdp_fld
  association to parent ZR_TDP_Table as _Table on $projection.TableName = _Table.TableName
{
  key tabname               as TableName,
  key fieldname             as FieldName,
      field_pos             as FieldPosition,
      is_key                as IsKey,
      transfer              as IsTransferred,
      relevant              as IsRelevant,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Table
}
