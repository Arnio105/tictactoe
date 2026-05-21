<#
.SYNOPSIS
    Send a Discord DM from the terminal using a bot.

.EXAMPLE
    # First-time setup (saves token + friend ID):
    .\Send-DiscordDM.ps1 -Message "Hi!" -Token "your_bot_token" -UserId "friend_user_id" -Save

    # After setup, just send a message:
    .\Send-DiscordDM.ps1 -Message "Hello!"

    # Override friend for a single message:
    .\Send-DiscordDM.ps1 -Message "Hey" -UserId "another_user_id"
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$Message,

    [string]$Token,
    [string]$UserId,
    [switch]$Save
)

$configPath = "$PSScriptRoot\discord_config.json"

# Load saved config
$config = @{ token = ""; defaultUserId = "" }
if (Test-Path $configPath) {
    $saved = Get-Content $configPath -Raw | ConvertFrom-Json
    $config.token = $saved.token
    $config.defaultUserId = $saved.defaultUserId
}

# Prefer explicit params over saved config
if (-not $Token)  { $Token  = $config.token.Trim() }
if (-not $UserId) { $UserId = $config.defaultUserId.Trim() }

if (-not $Token)  { Write-Error "No token found. Pass -Token or run once with -Save."; exit 1 }
if (-not $UserId) { Write-Error "No UserId found. Pass -UserId or run once with -Save."; exit 1 }

# Save config if requested
if ($Save) {
    @{ token = $Token; defaultUserId = $UserId } | ConvertTo-Json | Set-Content $configPath -Encoding utf8
    Write-Host "Config saved to $configPath"
}

$enc = New-Object System.Text.UTF8Encoding($false)
$client = New-Object System.Net.Http.HttpClient
$client.DefaultRequestHeaders.Add("Authorization", "Bot $Token")

try {
    # Open DM channel
    Write-Host "Opening DM channel..."
    $dmBody = New-Object System.Net.Http.StringContent(
        (ConvertTo-Json @{ recipient_id = $UserId }), $enc, "application/json"
    )
    $dmResponse = $client.PostAsync("https://discord.com/api/v10/users/@me/channels", $dmBody).Result
    $dmContent = $dmResponse.Content.ReadAsStringAsync().Result
    $channelId = [regex]::Match($dmContent, '"id"\s*:\s*"(\d+)"').Groups[1].Value
    Write-Host "DM channel opened: $channelId"

    # Send message
    Write-Host "Sending message..."
    $msgBody = New-Object System.Net.Http.StringContent(
        (ConvertTo-Json @{ content = $Message }), $enc, "application/json"
    )
    $msgResponse = $client.PostAsync("https://discord.com/api/v10/channels/$channelId/messages", $msgBody).Result
    $msgContent = $msgResponse.Content.ReadAsStringAsync().Result

    if ($msgResponse.IsSuccessStatusCode) {
        $msg = $msgContent | ConvertFrom-Json
        Write-Host "Message sent!"
    } else {
        Write-Host "Error: $msgContent"
    }
} catch {
    Write-Host "Error: $($_.Exception.Message)"
} finally {
    $client.Dispose()
}
