@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP Monitor: Tabellenstatus'
define root view entity ZR_TDP_MonTable
  as select from    ztdp_tab        as tab
    left outer join ztdp_stat       as stat        on stat.tabname = tab.tabname
    left outer join ztdp_ctl        as ctl         on ctl.group_id = tab.group_id
    left outer join ZI_TDP_StatusVH as status_text on status_text.Status = stat.status
    left outer join ZI_TDP_LevelVH  as level_text  on level_text.TdpLevel = tab.tdp_level
    left outer join ZI_TDP_ResultVH as transfer_text on transfer_text.RunResult = stat.last_transf_res
    left outer join ZI_TDP_ResultVH as trigger_text  on trigger_text.RunResult = stat.last_trgchk_res
{
  key tab.tabname                 as TableName,
      tab.group_id                as GroupId,
      tab.tdp_level               as TdpLevel,
      level_text.TdpLevelName,
      stat.status                 as Status,
      status_text.StatusName,
      stat.criticality            as Criticality,
      stat.status_text            as StatusText,
      ctl.last_batch              as LastBatch,
      stat.init_batch             as InitBatch,
      stat.min_batch              as MinBatch,
      stat.min_batch_at           as MinBatchAt,
      stat.last_transfer_at       as LastTransferAt,
      stat.last_transfer_ms       as LastTransferMs,
      stat.last_transf_res        as LastTransferResult,
      transfer_text.RunResultName as LastTransferResultName,
      stat.log_rows               as LogRows,
      stat.log_oldest_at          as LogOldestAt,
      stat.dpt_rows               as DptRows,
      stat.dpt_deleted            as DptDeleted,
      stat.his_rows               as HistoryRows,
      stat.counted_at             as CountedAt,
      stat.last_cleanup_at        as LastCleanupAt,
      stat.last_cleanup_del       as LastCleanupDeleted,
      stat.last_trgchk_at         as LastTriggerCheckAt,
      stat.last_trgchk_res        as LastTriggerCheckResult,
      trigger_text.RunResultName  as LastTriggerCheckResultName,
      stat.activated_at           as ActivatedAt,
      stat.activated_by           as ActivatedBy,
      stat.changes_per_day        as ChangesPerDay
}
