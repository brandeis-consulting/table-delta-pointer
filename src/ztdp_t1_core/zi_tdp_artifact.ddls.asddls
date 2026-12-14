@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Generierte Objekte einer Tabelle'
@Metadata.ignorePropagatedAnnotations: true
// Ein Satz je Objekt, das der Generator für die Tabelle anlegt. Die Liste folgt den Einstellungen;
// ob das Objekt schon generiert ist, sagt der Status der Tabelle. Historie und die View darauf
// gibt es ab Stufe 2. ADT_PATH ist der Pfad des Objekts in den ABAP Development Tools.
define view entity ZI_TDP_Artifact
  as select from ZI_TDP_TableObjects
{
  key TableName,
  key cast( 'L' as ztdp_artifact preserving type ) as ArtifactKind,
      cast( '10' as abap.numc(2) )                 as SortOrder,
      cast( 'TABL' as abap.char(4) )               as ObjectType,
      LogTable                                     as ObjectName,
      cast( concat( '/sap/bc/adt/ddic/tables/', lower( LogTable ) ) as abap.char(120) ) as AdtPath
}
union all select from ZI_TDP_TableObjects
{
  key TableName,
  key cast( 'P' as ztdp_artifact preserving type ) as ArtifactKind,
      cast( '20' as abap.numc(2) )                 as SortOrder,
      cast( 'TABL' as abap.char(4) )               as ObjectType,
      DptTable                                     as ObjectName,
      cast( concat( '/sap/bc/adt/ddic/tables/', lower( DptTable ) ) as abap.char(120) ) as AdtPath
}
union all select from ZI_TDP_TableObjects
{
  key TableName,
  key cast( 'H' as ztdp_artifact preserving type ) as ArtifactKind,
      cast( '30' as abap.numc(2) )                 as SortOrder,
      cast( 'TABL' as abap.char(4) )               as ObjectType,
      HistoryTable                                 as ObjectName,
      cast( concat( '/sap/bc/adt/ddic/tables/', lower( HistoryTable ) ) as abap.char(120) ) as AdtPath
}
where
  TdpLevel >= '2'
union all select from ZI_TDP_TableObjects
{
  key TableName,
  key cast( 'C' as ztdp_artifact preserving type ) as ArtifactKind,
      cast( '40' as abap.numc(2) )                 as SortOrder,
      cast( 'CLAS' as abap.char(4) )               as ObjectType,
      TransferClass                                as ObjectName,
      cast( concat( '/sap/bc/adt/oo/classes/', lower( TransferClass ) ) as abap.char(120) ) as AdtPath
}
union all select from ZI_TDP_TableObjects
{
  key TableName,
  key cast( 'V' as ztdp_artifact preserving type ) as ArtifactKind,
      cast( '50' as abap.numc(2) )                 as SortOrder,
      cast( 'DDLS' as abap.char(4) )               as ObjectType,
      ViewState                                    as ObjectName,
      cast( concat( '/sap/bc/adt/ddic/ddl/sources/', lower( ViewState ) ) as abap.char(120) ) as AdtPath
}
union all select from ZI_TDP_TableObjects
{
  key TableName,
  key cast( 'W' as ztdp_artifact preserving type ) as ArtifactKind,
      cast( '60' as abap.numc(2) )                 as SortOrder,
      cast( 'DDLS' as abap.char(4) )               as ObjectType,
      ViewHistory                                  as ObjectName,
      cast( concat( '/sap/bc/adt/ddic/ddl/sources/', lower( ViewHistory ) ) as abap.char(120) ) as AdtPath
}
where
  TdpLevel >= '2'
