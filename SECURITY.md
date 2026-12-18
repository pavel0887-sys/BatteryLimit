# Security policy

Battery Charge Limit changes firmware or vendor battery-control settings and runs with
administrator rights. Treat security reports seriously.

## Supported versions

| Version | Supported |
| --- | --- |
| 1.0 | Yes |
| 2.0 and earlier | No |

## Reporting a vulnerability

Please use GitHub's private vulnerability reporting for this repository rather than a public issue.
Include:

- the affected version;
- the Windows version and laptop model;
- a description of the problem;
- reproduction steps, if safe to share.

Avoid attaching private data such as serial numbers or unrelated logs. If the app's log is needed,
remove anything you do not want to make public.

## Scope and limitations

The project is a local Windows utility. It does not provide a network service and does not collect
telemetry. The ASUS, Huawei, and Lenovo backends are experimental and based on third-party protocol
information. They should not be treated as a security boundary. Only test vendor backends on hardware
you own or are authorized to manage.
