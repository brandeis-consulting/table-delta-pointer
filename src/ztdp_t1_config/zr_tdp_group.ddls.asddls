@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Konsistenzgruppe'
define root view entity ZR_TDP_Group
  as select from ztdp_grp
  association [0..*] to ZR_TDP_Table as _Table on $projection.GroupId = _Table.GroupId
{
  key group_id              as GroupId,
      description           as Description,
      interval_min          as IntervalMin,
      max_log_rows          as MaxLogRows,
      active                as IsActive,
      @Semantics.user.createdBy: true
      created_by            as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at            as CreatedAt,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Table
}
