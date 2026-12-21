# Troubleshooting Wazuh Log Ingestion

## Overview
My Wazuh agent on a Windows Server 2022 domain controller showed **Active**, but the dashboard wasn't usable for investigating its events. I traced the pipeline, fixed four issues, and verified the fix with a failed login.

**Pipeline:** DC → Wazuh agent → Wazuh manager → Filebeat → Wazuh indexer → Dashboard

**Environment:** Wazuh 4.14.6 agent, Ubuntu 22.04 Wazuh server, Windows Server 2022 DC (`khoo.local`), Windows 11 client

## Summary

| Symptom | Cause | Fix |
|---|---|---|
| Filebeat service in failed state | Filebeat 7.10.2 sandbox crashed on Ubuntu 22.04 (`pthread_create failed`) | Allowed the `rseq` system call in `filebeat.yml` |
| DC event times 3 hours ahead | Incorrect DC clock | Corrected the time zone and clock |
| Every alert appeared twice | `alerts.json` read by both a generic input and the Wazuh module | Disabled the generic input |
| `timestamp` Date Histogram error | Index template not loaded, so `timestamp` was mapped as `keyword` | Loaded the template and removed the old lab indices |

## 1. Filebeat crash
`systemctl status filebeat` showed the service had failed. Running `sudo filebeat -e` in the foreground exposed the error:

```
runtime/cgo: pthread_create failed: Operation not permitted
```

Fix, added to `/etc/filebeat/filebeat.yml`:

```yaml
seccomp:
  default_action: allow
  syscalls:
  - action: allow
    names:
    - rseq
```

## 2. Clock skew
The DC's event time was 3 hours ahead of the time Wazuh recorded for the same failed login. Accurate time matters for both Kerberos and incident timelines.

## 3. Duplicate alerts
![Duplicate alerts](screenshots/02-duplicate-alerts.png)

Only one Filebeat process was running, so I checked its config and found two readers for the same file. I set the generic `filebeat.inputs` entry to `enabled: false`.

## 4. Timestamp mapping
![Timestamp error](screenshots/01-timestamp-error.png)

Querying the field mapping showed `"type": "keyword"` instead of `"date"`. I downloaded the v4.14.6 `wazuh-template.json` and loaded it into the indexer. Templates only apply to new indices, so I deleted the old ones. This permanently removes their events from the dashboard, which was acceptable in a lab.

![Working histogram](screenshots/03-fixed-histogram.png)

## Verification
I entered a wrong password for a test user on the Windows 11 client. The DC logged **Event ID 4771** with status `0x18` (bad password), and it appeared in Wazuh with the user and source IP.

![Failed login in Wazuh](screenshots/04-4771-proof.png)

## Takeaways
- An **Active** agent does not mean logs are searchable. Test end to end.
- Check each stage of the pipeline before reinstalling anything.
- Domain failed logins can show up on the DC as 4771 or 4776, not only 4625.
