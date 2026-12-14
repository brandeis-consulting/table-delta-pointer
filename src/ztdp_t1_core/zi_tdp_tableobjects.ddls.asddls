@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Namen der generierten Objekte je Tabelle'
// Dieselbe Namensbildung wie ZCL_TDP_NAMING=>GET_NAMES: Präfixe der drei Tabellen aus den
// globalen Einstellungen, ohne Angabe ZDL_, ZDP_ und ZDH_. Ein Test hält beide gleich.
define view entity ZI_TDP_TableObjects
  as select from    ztdp_tab    as tab
    left outer join ztdp_global as gl on gl.settings_id = '1'
{
  key tab.tabname   as TableName,
      tab.tdp_level as TdpLevel,
      cast( concat( case when gl.prefix_log is null or gl.prefix_log = '' then 'ZDL_' else gl.prefix_log end,
                    tab.name_stem ) as ztdp_object_name ) as LogTable,
      cast( concat( case when gl.prefix_dpt is null or gl.prefix_dpt = '' then 'ZDP_' else gl.prefix_dpt end,
                    tab.name_stem ) as ztdp_object_name ) as DptTable,
      cast( concat( case when gl.prefix_his is null or gl.prefix_his = '' then 'ZDH_' else gl.prefix_his end,
                    tab.name_stem ) as ztdp_object_name ) as HistoryTable,
      cast( concat( 'ZCL_TDP_A_', tab.name_stem ) as ztdp_object_name ) as TransferClass,
      cast( concat( 'ZTDP_D1_', tab.name_stem ) as ztdp_object_name )   as ViewState,
      cast( concat( 'ZTDP_D2_', tab.name_stem ) as ztdp_object_name )   as ViewHistory
}
