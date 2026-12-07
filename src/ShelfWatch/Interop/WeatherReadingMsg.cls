/// Interoperability message representing an ingested warehouse humidity/weather reading
Class ShelfWatch.Interop.WeatherReadingMsg Extends Ens.Request
{

Property Uid As %String(MAXLEN = 128);

Property LocationId As %String(MAXLEN = 64);

Property RecordedAt As %String(MAXLEN = 32);

Property TemperatureC As %Numeric;

Property HumidityPct As %Numeric;

Property DewPointC As %Numeric;

Property RiskLevel As %String(MAXLEN = 32);

Property Source As %String(MAXLEN = 64);

Property Mode As %String(MAXLEN = 32);

Storage Default
{
<Data name="WeatherReadingMsgDefaultData">
<Subscript>"WeatherReadingMsg"</Subscript>
<Value name="1">
<Value>Uid</Value>
</Value>
<Value name="2">
<Value>LocationId</Value>
</Value>
<Value name="3">
<Value>RecordedAt</Value>
</Value>
<Value name="4">
<Value>TemperatureC</Value>
</Value>
<Value name="5">
<Value>HumidityPct</Value>
</Value>
<Value name="6">
<Value>DewPointC</Value>
</Value>
<Value name="7">
<Value>RiskLevel</Value>
</Value>
<Value name="8">
<Value>Source</Value>
</Value>
<Value name="9">
<Value>Mode</Value>
</Value>
</Data>
<DefaultData>WeatherReadingMsgDefaultData</DefaultData>
<Type>%Storage.Persistent</Type>
}

}
