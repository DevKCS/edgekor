@echo off
set BASE_URL=https://edgequake-api.sugarcloud.io
set WORKSPACE_ID=3a193a4c-ddc1-4956-9075-40f739295857
set ENDPOINT=%BASE_URL%/api/v1/query/sources
set BODY_FILE=%~dp0query-sources-body.json

echo Calling POST %ENDPOINT%
echo Workspace: %WORKSPACE_ID%
echo.

curl -s -X POST "%ENDPOINT%" -H "Content-Type: application/json" -H "X-Workspace-ID: %WORKSPACE_ID%" -d @"%BODY_FILE%"

echo.
echo Done.
pause
