# Verified Bug Reports for InterSystems Supply Chain Orchestrator CE `2026.1-1.7.3`

Both issues below were observed live on `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3` (IRIS `2026.1.0.234.1com`) and checked against existing issues `#1`–`#35` in [`intersystems-community/sco-bug-reports`](https://github.com/intersystems-community/sco-bug-reports/issues) to confirm they are **not duplicates**.

---

## Bug 1: Custom Data Model objects omit `Parameter DSTIME = "AUTO"`, so `%SynchronizeCube` and `SC.Core.Tasks.SynchCube` silently sync 0 new rows

**Suggested GitHub Issue Title:**  
`Data Model API: custom objects created via POST /scmodel/v1/objects omit DSTIME=AUTO, so DeepSee %SynchronizeCube ignores new rows`

### Environment
- Image: `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3`
- Namespace: `SC`

### Minimal Reproduction
1. Create a custom SCO object (e.g., `WeatherReading`) via `POST /api/SC/scmodel/v1/objects`.
2. Inspect `DSTIME` parameter on a built-in object vs the generated custom object:
   ```objectscript
   write "SupplyShipment DSTIME=", ##class(%Dictionary.CompiledParameter).%OpenId("SC.Data.SupplyShipment||DSTIME").Default, !
   set p = ##class(%Dictionary.CompiledParameter).%OpenId("SC.Data.WeatherReading||DSTIME")
   write "WeatherReading DSTIME=", $SELECT($ISOBJECT(p):p.Default, 1:"<MISSING>"), !
   write "WeatherReading Super=", ##class(%Dictionary.CompiledClass).%OpenId("SC.Data.WeatherReading").Super, !
   ```
3. Create a DeepSee cube on `SC.Data.WeatherReading`, build it once (`%BuildCube`), insert a new row into `SC_Data.WeatherReading`, and call `##class(%DeepSee.Utils).%SynchronizeCube("ShelfWatchHumidityCube", 0)`.

### Observed Output
```text
SupplyShipment DSTIME=AUTO
WeatherReading DSTIME=
WeatherReading Super=SC.Core.Data.CustomObjectBase
```
After inserting a new row (`78.0% RH`) and calling `%SynchronizeCube`, `GET /api/SC/scbi/v1/kpi/values/WarehouseHumidityAlert` continues returning the stale `61.9` value because `SC.Core.Data.CustomObjectBase` does not set `Parameter DSTIME = "AUTO"`.

### Expected Output
Custom objects generated via `/api/SC/scmodel/v1/objects` should inherit `DSTIME = "AUTO"` (matching built-in `SC.Data.*` classes) so DeepSee `%SynchronizeCube` and SCO's `SC.Core.Tasks.SynchCube` task keep KPIs and Analytics Cubes on custom objects up to date automatically.

### Workaround
Call `##class(%DeepSee.Utils).%BuildCube("<CustomCubeName>", 1, 0)` after inserting or updating custom object rows.

---

## Bug 2: `/usr/irissys/bin/irispython` fails with `ModuleNotFoundError: No module named 'iris'`

**Suggested GitHub Issue Title:**  
`SCO CE 2026.1-1.7.3: /usr/irissys/bin/irispython -c "import iris" fails with ModuleNotFoundError: No module named 'iris'`

### Environment
- Image: `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3` (`arm64`)

### Minimal Reproduction
```bash
docker compose exec sco /usr/irissys/bin/irispython -c "import iris"
```

### Observed Output
```text
Traceback (most recent call last):
  File "<string>", line 1, in <module>
ModuleNotFoundError: No module named 'iris'
```
Meanwhile, `/usr/irissys/dev/python/intersystems_irispython-5.3.1-cp38.cp39.cp310.cp311.cp312.cp313.cp314-cp38.cp39.cp310.cp311.cp312.cp313.cp314-manylinux2014_aarch64.manylinux_2_17_aarch64.whl` is present on disk, and in-process Embedded Python (`##class(%SYS.Python).Import("iris")`) succeeds.

### Expected Output
Running `/usr/irissys/bin/irispython -c "import iris"` inside the SCO Community Edition container should import the `iris` module cleanly out of the box (as documented for IRIS Embedded Python containers).

### Workaround
Run Python routines inside IRIS using `[ Language = python ]` classmethods or `##class(%SYS.Python).Import("iris")` inside `iris session IRIS -U SC`.
