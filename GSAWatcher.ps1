<#

.SYNOPSIS
    GSAWatcher - Provides anti-tampering protection for the Global Secure Access (GSA) Client.

.DESCRIPTION
    The GSAWatcher script provides anti-tampering protection for the Global Secure Access (GSA) Client by automatically
    restarting GSA services whenever they stop unexpectedly. This ensures continuous protection and secure connectivity
    without requiring any user intervention.

.NOTES
    Version: 1.0
    Author:  Mohammad Zmaili

.LINK
    https://github.com/mzmaili/GSAWatcher

.EXAMPLE
    .\GSAWatcher.ps1

#>


Function New-GSAWatcherTask{
    
    # PowerShell inline script for the scheduled task action
    $PSScript = @"
if (!((Get-Item -Path 'HKLM:\Software\Microsoft\Global Secure Access Client').Property -contains 'IsAntiTamperingDisabled') -or
    (Get-ItemPropertyValue -Path 'HKLM:\Software\Microsoft\Global Secure Access Client' -Name 'IsAntiTamperingDisabled') -ne 1) {
    Start-Sleep -Seconds 5
    Start-Service GlobalSecureAccessTunnelingService
    Start-Service GlobalSecureAccessEngineService
    Start-Service GlobalSecureAccessForwardingProfileService
    Start-Service GlobalSecureAccessClientManagerService
    exit
}
"@

    # Encode the script for use as a scheduled task command-line argument
    $encodedCommand = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($PSScript))

    # Define the task action
    $arg = "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encodedCommand"
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arg

    #Trigger when Global Secure Access Forwarding Profile Service stops
    $CIMTriggerClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler:MSFT_TaskEventTrigger
    $Trigger1 = New-CimInstance -CimClass $CIMTriggerClass -ClientOnly
    $Trigger1.Subscription = @"
    <QueryList><Query Id="0" Path="Microsoft-Windows-Global Secure Access Client-Operational"><Select Path="Microsoft-Windows-Global Secure Access Client-Operational">*[System[Provider[@Name='Microsoft-Windows-Global Secure Access Client'] and EventID=406]]</Select></Query></QueryList>
"@
    $Trigger1.Enabled = $True

    #Trigger when Global Secure Access Engine Service and/or Global Secure Access Tunneling Service stop
    $CIMTriggerClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler:MSFT_TaskEventTrigger
    $Trigger2 = New-CimInstance -CimClass $CIMTriggerClass -ClientOnly
    $Trigger2.Subscription = @"
    <QueryList><Query Id="0" Path="Microsoft-Windows-Global Secure Access Client-Operational"><Select Path="Microsoft-Windows-Global Secure Access Client-Operational">*[System[Provider[@Name='Microsoft-Windows-Global Secure Access Client'] and EventID=206]]</Select></Query></QueryList>
"@
    $Trigger2.Enabled = $True

    #Trigger when Global Secure Access Client Manager Service stops
    $CIMTriggerClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler:MSFT_TaskEventTrigger
    $Trigger3 = New-CimInstance -CimClass $CIMTriggerClass -ClientOnly
    $Trigger3.Subscription = @"
    <QueryList><Query Id="0" Path="Microsoft-Windows-Global Secure Access Client-Operational"><Select Path="Microsoft-Windows-Global Secure Access Client-Operational">*[System[Provider[@Name='Microsoft-Windows-Global Secure Access Client'] and EventID=705]]</Select></Query></QueryList>
"@
    $Trigger3.Enabled = $True

    #Set task principal
    $Prin = New-ScheduledTaskPrincipal -GroupId "SYSTEM"

    #Stop task if runs more than 60 seconds
    $Timeout = (New-TimeSpan -Seconds 60)

    #Set name of task
    $TaskName = "GSAWatcher"

    #Other settings on the task:
    $settings = New-ScheduledTaskSettingsSet -RunOnlyIfNetworkAvailable -StartWhenAvailable -DontStopIfGoingOnBatteries -ExecutionTimeLimit $Timeout

    #Create the task
    $task = New-ScheduledTask -Action $action -principal $Prin -Trigger @($Trigger1, $Trigger2, $Trigger3) -Settings $settings

    #Register the task
    Register-ScheduledTask -TaskName $TaskName -InputObject $task -TaskPath "\Microsoft\GlobalSecureAccess\" -Force -ErrorAction SilentlyContinue

}

New-GSAWatcherTask