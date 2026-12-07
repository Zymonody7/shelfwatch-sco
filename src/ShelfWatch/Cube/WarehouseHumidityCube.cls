/// Custom Analytics Cube for Harrisburg warehouse humidity and risk readings
Class ShelfWatch.Cube.WarehouseHumidityCube Extends %DeepSee.CubeDefinition [ DependsOn = SC.Data.WeatherReading, ProcedureBlock ]
{

Parameter DOMAIN = "ShelfWatch";

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="ShelfWatchHumidityCube" displayName="ShelfWatch Warehouse Humidity" description="Warehouse humidity telemetry and moisture risk levels" disabled="false" abstract="false" sourceClass="SC.Data.WeatherReading" namedFactNums="true" countMeasureName="%COUNT" bucketSize="8" bitmapChunkInMemory="false" precompute="0" disableListingGroups="false" enableSqlRestrict="false">
  <dimension name="locationId" displayName="Location ID" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="locationId" displayName="Location ID" sourceProperty="locationId" useDisplayValue="true" useAsFilter="true" factNumber="2" />
    </hierarchy>
  </dimension>
  <dimension name="riskLevel" displayName="Risk Level" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="riskLevel" displayName="Risk Level" sourceProperty="riskLevel" useDisplayValue="true" useAsFilter="true" factNumber="3" />
    </hierarchy>
  </dimension>
  <dimension name="source" displayName="Telemetry Source" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="source" displayName="Source" sourceProperty="source" useDisplayValue="true" useAsFilter="true" factNumber="4" />
    </hierarchy>
  </dimension>
  <measure name="maxHumidity" displayName="Max Humidity Pct" sourceProperty="humidityPct" aggregate="MAX" type="number" factNumber="1" />
  <measure name="avgHumidity" displayName="Avg Humidity Pct" sourceProperty="humidityPct" aggregate="AVG" type="number" factNumber="1" />
  <listing name="HumidityListing" listingType="table" fieldList="uid,locationId,recordedAt,temperatureC,humidityPct,dewPointC,riskLevel,source" />
</cube>
}

}
