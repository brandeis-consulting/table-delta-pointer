@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Status einer überwachten Tabelle'
define view entity ZI_TDP_TableStatus
  as select from ztdp_stat
{
  key tabname          as TableName,
      status           as Status,
      criticality      as Criticality,
      status_text      as StatusText,
      init_batch       as InitBatch,
      min_batch        as MinBatch,
      last_transfer_at as LastTransferAt,
      log_rows         as LogRows,
      dpt_rows         as DptRows,
      his_rows         as HistoryRows,
      activated_at     as ActivatedAt,
      activated_by     as ActivatedBy
}
