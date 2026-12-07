/// Custom Analytics Cube for total revenue by product across CrunchCo sales order lines
Class ShelfWatch.Cube.ProductRevenueCube Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.SalesOrderLine, SC.Data.Product), ProcedureBlock ]
{

Parameter DOMAIN = "ShelfWatch";

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="ShelfWatchRevenueCube" displayName="ShelfWatch Product Revenue" description="Sales order line revenue and quantity by product" disabled="false" abstract="false" sourceClass="SC.Data.SalesOrderLine" namedFactNums="true" countMeasureName="%COUNT" bucketSize="8" bitmapChunkInMemory="false" precompute="0" disableListingGroups="false" enableSqlRestrict="false">
  <dimension name="productId" displayName="Product ID" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="productId" displayName="Product ID" sourceProperty="productId" useDisplayValue="true" useAsFilter="true" factNumber="2" />
    </hierarchy>
  </dimension>
  <dimension name="productName" displayName="Product Name" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="productName" displayName="Product Name" sourceExpression="##class(ShelfWatch.Cube.ProductRevenueCube).GetProductName(%source.productId)" useDisplayValue="true" useAsFilter="true" factNumber="3" />
    </hierarchy>
  </dimension>
  <dimension name="status" displayName="Line Status" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="status" displayName="Line Status" sourceProperty="status" useDisplayValue="true" useAsFilter="true" factNumber="4" />
    </hierarchy>
  </dimension>
  <measure name="totalRevenue" displayName="Total Revenue" sourceProperty="value" aggregate="SUM" type="number" factNumber="1" />
  <measure name="totalQty" displayName="Total Quantity" sourceProperty="quantity" aggregate="SUM" type="number" factNumber="2" />
  <listing name="RevenueListing" listingType="table" fieldList="uid,salesOrderId,productId,quantity,value,status" />
</cube>
}

ClassMethod GetProductName(pProductId As %String) As %String
{
    if $GET(pProductId) = "" quit "Unknown"
    set name = ""
    &sql(SELECT name INTO :name FROM SC_Data.Product WHERE uid = :pProductId)
    if (SQLCODE '= 0) || (name = "") quit pProductId
    quit name
}

}
