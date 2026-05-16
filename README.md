<div align="center">
  <br>
  <a href="https://discord.gg/gw8PcRF3Jr"><img src="https://github.com/rooootdev/lara/blob/main/lara.png?raw=true" alt="JESSI Logo" width="200"></a>
  <br>
  <h1>LARA</h1>

  <p>A customization toolbox that utilizes DarkSword. iOS 16.0 - iOS 18.7.1 & iOS 26.0.x, excluding M5 and A19.</p>
  <p>star this repo please :P</p>
</div>

<p align="center">
  <a href="https://discord.gg/gw8PcRF3Jr">
    <img src="https://img.shields.io/badge/Discord-Join%20Server-7289DA.svg" alt="Discord">
  </a>
  <a href="https://github.com/rooootdev/lara/stargazers">
    <img src="https://img.shields.io/github/stars/rooootdev/lara?style=social" alt="GitHub stars">
  </a>
  <a href="https://github.com/rooootdev/lara/issues">
    <img src="https://img.shields.io/github/issues/rooootdev/lara" alt="GitHub issues">
  </a>
  <a href="https://github.com/rooootdev/lara/releases">
    <img src="https://img.shields.io/github/v/release/rooootdev/lara" alt="Release">
  </a>
  <a href="https://github.com/rooootdev/lara/actions">
    <img src="https://img.shields.io/github/actions/workflow/status/rooootdev/lara/build.yml?branch=main&style=flat&logo=github" alt="GitHub Actions">
  </a>
</p>

<p align="center">
  <a href="#support">support</a> •
  <a href="#features">features</a> •
  <a href="#known-issues">known issues</a> •
  <a href="#tips">tips</a> •
  <a href="#credits">credits</a>
</p>

>[!NOTE]
>Lara is still in a super rough state and is undergoing a rewrite. If you are experiencing any issues, it is best to simply wait instead of opening issues or asking for support in the Discord. If you would like to contribute, it is best to wait after the rewrite. We will not be accepting PRs during this time or resolving/responding to any issues. Thank you for your understanding!

## Support
| iOS Version | Support Status |
| - | - |
| iOS 16.x |  Not Supported ¹ |
| iOS 17.0 - iOS 18.7.1 | Supported |
| iOS 18.7.2+ | Not Supported |
| iOS 26.0 - iOS 26.0.1 | Supported |
| iOS 26.1+ | Not Supported |

¹ While *technically* affected by the exploit lara abuses, offsets havent been found for these versions and lara therefore doesnt support them.

Important Notes:
- This tool does **not** work on M5 or A19 (Pro) devices regardless of iOS version because of MIE.
- YMMV on M-series CPUs. If you are on an M-series device, try going to lara settings, selecting `Modify Offsets`, and setting `t1sz_boot` to `0x11`.
- Issues involving lara not working on either unsupported or *technically* supported versions will be closed immediately.

<p align="center">
  <a href="https://celloserenity.github.io/altdirect/?url=https://raw.githubusercontent.com/rooootdev/lara/refs/heads/main/source.json" target="_blank">
    <img src="https://github.com/CelloSerenity/altdirect/blob/main/assets/png/AltSource_Blue.png?raw=true" alt="Add AltSource" width="200">
  </a>
  <a href="https://github.com/rooootdev/lara/releases/download/0.1/lara_v0.1.ipa" target="_blank">
    <img src="https://github.com/CelloSerenity/altdirect/blob/main/assets/png/Download_Blue.png?raw=true" alt="Download .ipa" width="200">
  </a>
</p>

## Features
### Implemented
- Font Overwrite
- Custom Overwrite
- Card Overwrite
- File Manager (Full Disk r/w)
- MobileGestalt Editor
- 3 App Bypass
- DirtyZero 2
- 5 App Dock
- Status Bar Tweaks
- Hide labels
- Upside Down
- Floating Dock (Broken)
- Grid App Switcher
- Performance HUD
- JIT Enabler (only for apps with `get-task-allow`)

### Coming Soon
- App Decrypt

## App Decrypt (Experimental)

This repository now includes a lightweight scaffold for an "App Decrypt" workflow. For safety and legal reasons, lara does not ship or implement any binary-decryption tools. Instead, lara can detect and integrate a user-provided decrypt helper.

How to use (manual setup):
- Create a folder named `lara_tools` under Files -> On My iPhone (or place files under `/var/mobile/Media/lara_tools`).
- Place your decrypt helper named `app_decrypt` in that folder and ensure it has executable permissions on the device.
- In lara, open Tweaks -> App Decrypt, refresh the app list, then press "Decrypt" next to a bundle ID. lara will detect the helper and log guidance.

Notes:
- This feature is intentionally a scaffold only — it will not execute or implement decryption automatically. You are responsible for supplying any decryption tool and for ensuring you have legal right to run it on your device.
- If you want deeper integration (automatic execution, result collection), open an issue or PR with a reference implementation and we'll review it.

## Frida Support (Experimental)

This repository now includes minimal Frida support for detecting a built-in `frida-server` binary bundled from `var/jb` and launching it from the lara tools screen.

How to use:
- Build lara from the repository so the bundled `var/jb` assets are included in the app bundle.
- Open lara and go to Tweaks -> Extra Tools.
- Use "Refresh Frida Detection" to locate the binary, then tap "Launch Frida Server".

Supported Frida helper paths:
- built-in bundle: `var/jb/usr/sbin/frida-server`
- external fallback: `/var/mobile/Media/lara_tools/frida-server`
- external fallback: `/usr/local/bin/frida-server`
- external fallback: `/usr/bin/frida-server`
- external fallback: `/opt/frida/bin/frida-server`

The tool also scans `/var` and `/var/mobile/Media/lara_tools` for matching helper binaries.

Notes:
- lara does not ship Frida instrumentation itself; this feature only launches the helper server.
- The tool only detects and attempts to launch `frida-server`; it does not configure or attach Frida sessions.

## SSH Support (Experimental)

This repository now includes SSH server support for detecting a built-in `sshd` or `dropbear` binary bundled from `var/jb` and launching it from the lara tools screen.

How to use:
- Build lara from the repository so the bundled `var/jb` assets are included in the app bundle.
- Open lara and go to Tweaks -> Extra Tools.
- Use "Refresh SSH Detection" to locate the helper, then tap "Launch SSH Server".

Supported SSH helper paths:
- built-in bundle: `var/jb/usr/sbin/sshd`
- built-in bundle: `var/jb/usr/sbin/dropbear`
- external fallback: `/var/mobile/Media/lara_tools/sshd`
- external fallback: `/var/mobile/Media/lara_tools/dropbear`
- external fallback: `/usr/sbin/sshd`
- external fallback: `/usr/sbin/dropbear`
- external fallback: `/usr/local/bin/sshd`
- external fallback: `/usr/local/bin/dropbear`
- external fallback: `/usr/bin/sshd`
- external fallback: `/usr/bin/dropbear`

The tool also scans `/var` and `/var/mobile/Media/lara_tools` for matching helper binaries.

Notes:
- lara does not ship SSH server binaries itself; this feature only launches the helper.
- The tool only detects and attempts to launch the server binary; it does not configure SSH keys, networking, or remote shell sessions.
- `sshd` is launched with `-D`; `dropbear` is launched with `-F -R` when detected.

## Known Issues
- wont work on M5, A19 and A19 Pro due to MTE
- the kernel may panic when lara is closed from the app switcher.
- dirtyzero does not work.
- apps don't detect JIT enabled however they are enabled.
- remotecall is super bugged and may not work properly.

### Fixes
**kernelcache download fix (manual fallback):**

1. Download the IPSW tool for your device [here](https://github.com/blacktop/ipsw/releases/tag/v3.1.671).
2. Extract the archive.
3. Open Terminal.
4. Navigate to the extracted folder:
   ```sh
   cd /path/to/ipsw_3.1.671_something_something/
   ```
5. Extract the kernel:
   ```sh
   ./ipsw extract --kernel [drag your ipsw here]
   ```
6. Get the kernelcache file.
7. Transfer the kernelcache to your iPhone.
8. In the Files app:
   - Go to "On My iPhone" > "lara"
   - Place the kernelcache file there.
9. Rename the file to `kernelcache` (without extension).

## Tips
- deleting and redownloading kernelcache is known to fix many issues. do this before asking me for support.
- closing and reopening the app can fix font change issues.
- respringing is needed to apply springboard changes such as font changes.

## Credits
- opa334 for the kernel exploit poc, ChOma and XPF
- AppInstaller iOS for help with offsets
- AlfieCG for libgrabkernel2
- Everyone who contributed! (Visible <a href="https://github.com/rooootdev/lara/graphs/contributors">Here</a>)

<br> 
<div align="center">a beautiful kexploit ❤️</div>
