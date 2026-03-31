# GSAWatcher
The **GSAWatcher script** provides anti-tampering protection for the **Global Secure Access (GSA) Client** by automatically restarting GSA services whenever they stop unexpectedly. This ensures continuous protection and secure connectivity without requiring any user intervention.

# What challenge GSAWatcher solves
Organizations relying on Global Secure Access (GSA) need assurance that the GSA Client remains operational at all times. GSA services may stop unexpectedly due to system issues, software conflicts, or unauthorized tampering. When GSA services are down, all protections and capabilities provided by Global Secure Access — including security policies, Conditional Access integration, and traffic forwarding profiles — are inactive, leaving the device unprotected.

The **GSAWatcher script** addresses this challenge by monitoring GSA Client service events and automatically restarting all GSA services when a service stop is detected, ensuring uninterrupted protection.

> [!NOTE]
> If an administrator or helpdesk needs to intentionally disable GSA (e.g., for troubleshooting), the auto-restart behavior can be suppressed by setting the `IsAntiTamperingDisabled` registry value to `1` under `HKLM:\Software\Microsoft\Global Secure Access Client`. When this value is set, the script will not restart stopped services.

# How GSAWatcher works

GSAWatcher operates through a lightweight, event-driven mechanism that requires no persistent background process or agent. The script registers a **Windows Scheduled Task** that responds in real time to GSA Client service stop events.

### Deployment

Running `GSAWatcher.ps1` creates a scheduled task named **GSAWatcher** under the `\Microsoft\GlobalSecureAccess\` task folder. The task:

- Runs under the **SYSTEM** security context — no stored credentials required.
- Executes only when triggered by specific event log entries — zero CPU/memory overhead at idle.
- Enforces a **60-second execution time limit** per invocation to prevent runaway processes.

### Event-driven triggers

The task subscribes to the **Microsoft-Windows-Global Secure Access Client-Operational** event log and activates on the following events:

| Event ID | Description |
|----------|-------------|
| **406** | Global Secure Access Forwarding Profile Service stopped |
| **206** | Global Secure Access Engine Service / Tunneling Service stopped |
| **705** | Global Secure Access Client Manager Service stopped |

When a trigger fires, the task executes the following sequence:

1. **Registry check** — Reads `HKLM:\Software\Microsoft\Global Secure Access Client\IsAntiTamperingDisabled`.
2. **Decision gate**:
   - If the value is **absent or not equal to `1`**, the task proceeds to restart all GSA services.
   - If the value **equals `1`**, the task exits immediately — this is the administrator override (see [How to suppress auto-restart](#how-to-suppress-auto-restart)).
3. **Service restart** — The following services are restarted:

   | Service name | Role |
   |--------------|------|
   | `GlobalSecureAccessTunnelingService` | Creates the secure tunnel to the Global Secure Access cloud for traffic forwarding |
   | `GlobalSecureAccessEngineService` | Evaluates network traffic and determines how it should be handled |
   | `GlobalSecureAccessForwardingProfileService` | Applies traffic forwarding profile rules from Entra |
   | `GlobalSecureAccessClientManagerService` | Manages client health, lifecycle, and connectivity state |

### Security considerations

- **No credentials stored** — The task runs as SYSTEM; no service accounts or secrets are required.
- **Tamper-resistant by design** — The task is registered under a protected task path and only SYSTEM or local administrators can modify or remove it.
- **Controlled override** — The registry-based kill switch (`IsAntiTamperingDisabled`) ensures authorized personnel can disable auto-restart without removing the task, preserving the audit trail in Task Scheduler history.

## Script requirements
- Global Secure Access Client must be installed before running the script.
- Intune license, if you need to push the script using Microsoft Intune.

## How to use the script
- Download the `GSAWatcher.ps1` script from [this](https://github.com/mzmaili/GSAWatcher) GitHub repo.
- Execute the `GSAWatcher.ps1` script as an administrator, either directly on the device, via Intune, through Group Policy, or using SCCM.

## Running the script using Intune
1.	Sign in to the [Microsoft Intune admin center](https://intune.microsoft.com/) with the appropriate roles.
2.	Navigate to **Devices** > **Windows** > **Scripts and remediations**.
3. Open **Platform scripts** tab, click on **Add**, to add a new script as the following:
   - In **Basics** tab, enter a name (e.g., 'GSAWatcher Script').
   - In **Script settings** tab, select the script location and set all values to **No**.
     
     ![Intune script settings configuration](/media/Script_settings.png "Intune script settings configuration")
     
   - In **Assignments** tab, click on **Add all devices**.
   - In **Review + add** tab, click on **Add** button.

## How to suppress auto-restart
To intentionally disable the anti-tampering behavior (e.g., for troubleshooting), set the following registry value:
```PowerShell
Set-ItemProperty -Path "HKLM:\Software\Microsoft\Global Secure Access Client" -Name "IsAntiTamperingDisabled" -Value 1 -Type DWord
```
To re-enable anti-tampering:
```PowerShell
Remove-ItemProperty -Path "HKLM:\Software\Microsoft\Global Secure Access Client" -Name "IsAntiTamperingDisabled"
```

## How to Roll Back the Changes
Remove the **GSAWatcher** scheduled task by running the following PowerShell command as an Administrator:
```PowerShell
Unregister-ScheduledTask -TaskName "GSAWatcher" -TaskPath "\Microsoft\GlobalSecureAccess\" -Confirm:$false
```

## Frequently asked questions
### Does this script change anything?
Yes, it creates a **Scheduled Task** entry named **GSAWatcher** under the **Microsoft\GlobalSecureAccess** folder.

### Does this script require any PowerShell module to be installed?
No, the script does not require any PowerShell module.

### Can I temporarily disable the auto-restart behavior?
Yes, set the `IsAntiTamperingDisabled` registry value to `1` under `HKLM:\Software\Microsoft\Global Secure Access Client`. The script will skip restarting services when this value is set.

### Which services does this script restart?
It restarts all four GSA Client services: **GlobalSecureAccessTunnelingService**, **GlobalSecureAccessEngineService**, **GlobalSecureAccessForwardingProfileService**, and **GlobalSecureAccessClientManagerService**.

## License
This project is licensed under the [MIT License](LICENSE).
