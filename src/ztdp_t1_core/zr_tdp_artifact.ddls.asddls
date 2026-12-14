@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'TDP: Generierte Objekte'
// Wurzel ohne Verhalten: Grundlage der Projektion ZC_TDP_ARTIFACT, die Link und
// Vorhandensein als virtuelle Elemente ergänzt. Die Konsistenzgruppe dient der Zugriffskontrolle.
define root view entity ZR_TDP_Artifact
  as select from    ZI_TDP_Artifact   as art
    left outer join ZI_TDP_ArtifactVH as kind_text on kind_text.ArtifactKind = art.ArtifactKind
    left outer join ztdp_tab          as tab       on tab.tabname = art.TableName
{
  key art.TableName,
  key art.ArtifactKind,
      kind_text.ArtifactKindName,
      art.SortOrder,
      art.ObjectName,
      art.ObjectType,
      art.AdtPath,
      tab.group_id as GroupId
}
