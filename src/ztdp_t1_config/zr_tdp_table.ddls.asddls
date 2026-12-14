@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Überwachte Tabelle'
define root view entity ZR_TDP_Table
  as select from ztdp_tab
  composition [0..*] of ZR_TDP_Field       as _Field
  association [0..1] to ZR_TDP_Group       as _Group  on $projection.GroupId = _Group.GroupId
  association [0..1] to ZI_TDP_TableStatus as _Status on $projection.TableName = _Status.TableName
{
  key tabname               as TableName,
      group_id              as GroupId,
      name_stem             as NameStem,
      tdp_level             as TdpLevel,
      keep_dpt              as KeepDpt,
      retention_his         as RetentionHistory,
      retention_del         as RetentionDeleted,
      trigger_type          as TriggerType,
      error_mode            as ErrorMode,
      filter_archive        as FilterArchive,
      client_filter         as ClientFilter,
      thr_backlog           as ThresholdBacklog,
      thr_log_age           as ThresholdLogAge,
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
      _Field,
      _Group,
      _Status
}
