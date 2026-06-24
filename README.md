# SMEC Flexible Azure Landing Zone - Bicep v2

This version avoids newer Bicep safe-access syntax and nested for-expression contexts that may fail in some Azure Cloud Shell versions.

## Minimal deploy
```bash
az deployment sub validate \
  --location eastus \
  --template-file ./main.bicep \
  --parameters ./samples/minimal.parameters.json

az deployment sub what-if \
  --location eastus \
  --template-file ./main.bicep \
  --parameters ./samples/minimal.parameters.json

az deployment sub create \
  --name landingzone-$(date +%Y%m%d%H%M%S) \
  --location eastus \
  --template-file ./main.bicep \
  --parameters ./samples/minimal.parameters.json
```
