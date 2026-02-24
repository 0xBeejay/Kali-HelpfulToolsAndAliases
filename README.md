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
├── activedirectory/  PowerView, Rubeus, Mimikatz, SharpHound, Certify, Whisker, Powermad
├── enumeration/      linpeas, winPEAS, pspy, Seatbelt, SharpUp, LinEnum, deepce
├── privesc/          GodPotato, PrintSpoofer, JuicyPotatoNG, RunasCs, FullPowers, PowerUp
├── shells/           nc.exe, nc64.exe, Invoke-PowerShellTcp
├── pivoting/         chisel (linux/windows), ligolo-ng (proxy/agent)
├── credentials/      LaZagne, DonPAPI
├── coercion/         PetitPotam, SpoolSample
├── kerberos/         kerbrute, krbrelayx
├── gpo/              SharpGPOAbuse
├── web/              ysoserial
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
./install.sh --dry-run    # Preview what would be done (no changes)
```

## Shell Aliases

After install, these aliases are available:

| Alias | Description |
|-------|-------------|
| `tools` | `cd ~/tools` |
| `repos` | `cd ~/tools/repos` |
| `serve` | HTTP server on port 80 in tools/ (for file transfers) |
| `serve8` | HTTP server on port 8000 in tools/ |
| `ad` | `cd ~/tools/activedirectory` |
| `privesc` | `cd ~/tools/privesc` |
| `enum` | `cd ~/tools/enumeration` |
| `shells` | `cd ~/tools/shells` |
| `pivot` | `cd ~/tools/pivoting` |
| `creds` | `cd ~/tools/credentials` |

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

Downloads are auto-categorized into subdirectories based on filename matching. If a tool doesn't match any category, it goes in the `~/tools/` root.

## Idempotent

Safe to run multiple times — skips anything already installed/downloaded. Run it again after a while to pull latest repo updates.

## Tool Categories

| Category | Directory | Use Case |
|----------|-----------|----------|
| **AD** | `activedirectory/` | Active Directory enumeration and exploitation (Rubeus, SharpHound, PowerView, Mimikatz, Certify) |
| **Privesc** | `privesc/` | Windows/Linux privilege escalation (Potatoes, PrintSpoofer, RunasCs, PowerUp) |
| **Enum** | `enumeration/` | Host enumeration (PEAS suite, pspy, Seatbelt, LinEnum) |
| **Shells** | `shells/` | Reverse shells and connectivity (nc.exe, nishang) |
| **Pivot** | `pivoting/` | Tunneling and pivoting (chisel, ligolo-ng) |
| **Creds** | `credentials/` | Credential harvesting (LaZagne, DonPAPI) |
| **Coercion** | `coercion/` | Authentication coercion (PetitPotam, SpoolSample, PrinterBug) |
| **Kerberos** | `kerberos/` | Kerberos attacks (kerbrute, krbrelayx, targetedKerberoast) |
| **GPO** | `gpo/` | Group Policy abuse (SharpGPOAbuse, GPOddity) |
| **Web** | `web/` | Web exploitation (ysoserial) |
