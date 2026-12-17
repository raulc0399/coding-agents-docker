#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$ScriptDir = Split-Path -Parent (Resolve-Path $PSCommandPath)
. "$ScriptDir\lib\env_mounts.ps1"

$ComposeFile = "$ScriptDir\pi\docker-compose.yml"
$HostWorkdir = (Get-Location).Path
$ProjectName = Split-Path $HostWorkdir -Leaf
$ContainerWorkdir = "/workspace/$ProjectName"

$RunningContainer = Find-AgentContainer 'pi' $HostWorkdir
$Attach = $false
$ContainerName = Resolve-ContainerName "d-pi-$ProjectName" $RunningContainer ([ref]$Attach)
if ($Attach) {
  docker exec -it $ContainerName pi-entrypoint
  Stop-AgentContainerIfDone $ContainerName 'pi'
  exit 0
}

$EnvMounts = Get-EnvNullMounts $HostWorkdir $ContainerWorkdir
$PiConfigDir = if ([string]::IsNullOrEmpty($env:PI_CONFIG_DIR)) { "$HOME\.pi" } else { $env:PI_CONFIG_DIR }
$PiConfigDir = $PiConfigDir -replace '^~', $HOME
$ConfigMount = Get-AgentConfigMountArgs $PiConfigDir '/home/agent/.pi'
$PiAgentDir = Join-Path $PiConfigDir 'agent'
if (-not (Test-Path $PiAgentDir)) { New-Item -ItemType Directory -Path $PiAgentDir -Force | Out-Null }
$AzureConfigDir = if ([string]::IsNullOrEmpty($env:AZURE_CONFIG_DIR)) { "$HOME\.azure" } else { $env:AZURE_CONFIG_DIR }
$AzureMount = Get-AgentConfigMountArgs $AzureConfigDir '/home/agent/.azure'
$TerraformConfigDir = if ($env:APPDATA) { "$env:APPDATA\terraform.d" } else { "$HOME/.terraform.d" }
$TerraformConfigFile = if ($env:TF_CLI_CONFIG_FILE) { $env:TF_CLI_CONFIG_FILE } elseif ($env:APPDATA) { "$env:APPDATA\terraform.rc" } else { "$HOME/.terraformrc" }
$TerraformMount = Get-AgentConfigMountArgs $TerraformConfigDir '/home/agent/.terraform.d'
$TerraformConfigMount = Get-AgentConfigFileMountArgs $TerraformConfigFile '/home/agent/.terraformrc'
$AgentsMount = Get-AgentConfigMountArgs "$HOME\.agents" '/home/agent/.agents'
$AgentArgs = Get-AgentInstructionsArgs $HostWorkdir '/home/agent/.pi/agent/AGENTS.md'
$PortArgs = Get-AgentPortArgs

# Load the host MCP token for the Pi container.
$HostMcpToken = Get-Content -Raw "$HOME\.config\mcp-runner\token"
if ($null -eq $HostMcpToken) { $HostMcpToken = "" }
$HostMcpToken = $HostMcpToken.Trim()

$env:HOST_UID          = '1000'
$env:HOST_GID          = '1000'
$env:HOST_WORKDIR      = $HostWorkdir
$env:CONTAINER_WORKDIR = $ContainerWorkdir
$env:HOST_MCP_TOKEN    = $HostMcpToken

docker compose -f $ComposeFile run --rm -d --entrypoint sleep --name $ContainerName `
  --label "${AGENT_CONTAINER_LABEL}=pi" `
  --label "${AGENT_WORKDIR_LABEL}=$HostWorkdir" `
  @EnvMounts @ConfigMount @AzureMount @TerraformMount @TerraformConfigMount @AgentsMount @AgentArgs @PortArgs `
  pi infinity | Out-Null

docker exec -it $ContainerName pi-entrypoint
Stop-AgentContainerIfDone $ContainerName 'pi'
