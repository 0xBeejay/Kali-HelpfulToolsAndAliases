# Beejay Toolset

Automated tool installer for fresh Kali/Parrot VMs. One script to download, install, and organize everything needed for OSEP-style Active Directory pentesting and general red team engagements.

## Quick Start

```bash
git clone https://github.com/0xBeejay/Beejay-Toolset.git
cd Beejay-Toolset
chmod +x install.sh
./install.sh
```

## What It Does

- Installs APT packages (impacket, netexec, evil-winrm, bloodhound, etc.)
- Installs Python tools via pipx (certipy, bloodhound-ce-python, coercer, etc.)
- Downloads standalone binaries and scripts (Rubeus, mimikatz, SharpHound, linpeas, chisel, ligolo-ng, etc.)
- Clones useful GitHub repos (impacket, Certipy, nishang, krbrelayx, etc.)
- Extracts archives (zip/gz/tar.gz) automatically
- Sets up shell aliases for quick navigation
- Organizes everything into categorized subdirectories

## Directory Layout

```
~/tools/
├── bin/
│   ├── ad/          PowerView, Rubeus, Mimikatz, SharpHound, Certify, Whisker, Powermad
│   ├── privesc/     GodPotato, PrintSpoofer, JuicyPotatoNG, RunasCs, FullPowers, PowerUp
│   ├── enum/        linpeas, winPEAS, pspy, Seatbelt, SharpUp, LinEnum, deepce
│   ├── shells/      nc.exe, nc64.exe, Invoke-PowerShellTcp
│   ├── pivot/       chisel (linux/windows), ligolo-ng (proxy/agent)
│   ├── creds/       LaZagne, DonPAPI
│   ├── coercion/    PetitPotam, SpoolSample
│   ├── kerberos/    kerbrute, krbrelayx
│   ├── gpo/         SharpGPOAbuse
│   └── web/         ysoserial
└── repos/
    ├── impacket/
    ├── Certipy/
    ├── nishang/
    ├── krbrelayx/
    └── ...
```

## Running Individual Sections

Don't need everything? Run specific sections:

```bash
./install.sh apt          # APT packages only
./install.sh pipx         # Python tools only
./install.sh downloads    # Standalone binaries only
./install.sh repos        # Git repos only
./install.sh extract      # Extract archives only
./install.sh aliases      # Shell aliases only
```

## Shell Aliases

After install, these aliases are available:

| Alias | Description |
|-------|-------------|
| `tools` | `cd ~/tools` |
| `bins` | `cd ~/tools/bin` |
| `repos` | `cd ~/tools/repos` |
| `serve` | HTTP server on port 80 in bin/ (for file transfers) |
| `serve8` | HTTP server on port 8000 in bin/ |
| `ad` | `cd ~/tools/bin/ad` |
| `privesc` | `cd ~/tools/bin/privesc` |
| `enum` | `cd ~/tools/bin/enum` |
| `shells` | `cd ~/tools/bin/shells` |
| `pivot` | `cd ~/tools/bin/pivot` |

## Customization

Edit `tools.txt` to add or remove tools. The format is section-based:

```
[apt]
package-name

[pipx]
python-package

[downloads]
https://url/to/tool.exe | filename.exe | +x

[repos]
https://github.com/user/repo.git | directory-name
```

## Idempotent

Safe to run multiple times — skips anything already installed/downloaded. Run it again after a while to pull latest repo updates.

## Tool Categories

| Category | Use Case |
|----------|----------|
| **AD** | Active Directory enumeration and exploitation (Rubeus, SharpHound, PowerView, Mimikatz, Certify) |
| **Privesc** | Windows/Linux privilege escalation (Potatoes, PrintSpoofer, RunasCs, PowerUp) |
| **Enum** | Host enumeration (PEAS suite, pspy, Seatbelt, LinEnum) |
| **Shells** | Reverse shells and connectivity (nc.exe, nishang) |
| **Pivot** | Tunneling and pivoting (chisel, ligolo-ng) |
| **Creds** | Credential harvesting (LaZagne, DonPAPI) |
| **Coercion** | Authentication coercion (PetitPotam, SpoolSample, PrinterBug) |
| **Kerberos** | Kerberos attacks (kerbrute, krbrelayx, targetedKerberoast) |
| **GPO** | Group Policy abuse (SharpGPOAbuse, GPOddity) |
| **Web** | Web exploitation (ysoserial) |
