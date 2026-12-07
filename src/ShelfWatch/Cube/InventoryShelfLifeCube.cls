/// Custom Analytics Cube for CrunchCo FEFO shelf-life classification as of 2026-12-11
Class ShelfWatch.Cube.InventoryShelfLifeCube Extends %DeepSee.CubeDefinition [ DependsOn = SC.Data.ProductInventory, ProcedureBlock ]
{

Parameter DOMAIN = "ShelfWatch";

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="ShelfWatchInventoryCube" displayName="ShelfWatch Inventory Shelf Life" description="Shelf life classification relative to CrunchCo snapshot 2026-12-11" disabled="false" abstract="false" sourceClass="SC.Data.ProductInventory" namedFactNums="true" countMeasureName="%COUNT" bucketSize="8" bitmapChunkInMemory="false" precompute="0" disableListingGroups="false" enableSqlRestrict="false">
  <dimension name="shelfLifeBucket" displayName="Shelf Life Bucket" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="bucket" displayName="Bucket" sourceExpression="##class(ShelfWatch.Cube.InventoryShelfLifeCube).GetShelfLifeBucket(%source.quantity,%source.expirationDate)" useDisplayValue="true" useAsFilter="true" factNumber="2" />
    </hierarchy>
  </dimension>
  <dimension name="productId" displayName="Product ID" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="productId" displayName="Product ID" sourceProperty="productId" useDisplayValue="true" useAsFilter="true" factNumber="3" />
    </hierarchy>
  </dimension>
  <dimension name="siteLocationId" displayName="Warehouse Location" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="siteLocationId" displayName="Location ID" sourceProperty="siteLocationId" useDisplayValue="true" useAsFilter="true" factNumber="4" />
    </hierarchy>
  </dimension>
  <measure name="totalQuantity" displayName="Total Quantity" sourceProperty="quantity" aggregate="SUM" type="number" factNumber="1" />
  <listing name="ShelfLifeListing" listingType="table" fieldList="uid,productId,lotNumber,siteLocationId,quantity,expirationDate" />
</cube>
}

ClassMethod GetShelfLifeBucket(pQty As %Numeric, pExp As %String) As %String
{
    if +pQty <= 0 quit "OutOfStock"
    set expDate = $EXTRACT($GET(pExp), 1, 10)
    if expDate = "" quit "Unknown"
    set d = $ZDATEH(expDate, 3, , , , , , -1)
    if d < 0 quit "Unknown"
    set refD = $ZDATEH("2026-12-11", 3)
    set cutD = $ZDATEH("2027-01-01", 3)
    if d < refD quit "Expired"
    if d '> cutD quit "Expiring3Weeks"
    quit "Good"
}

}
