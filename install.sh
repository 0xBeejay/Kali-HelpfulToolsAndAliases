#!/bin/bash

###############################################################################
# Beejay Toolset Installer
# Fresh Kali/Parrot VM quick setup — downloads, installs, and organizes
# everything needed for OSEP / AD pentesting from a single script.
#
# Usage:
#   ./install.sh              # Full install
#   ./install.sh apt          # APT packages only
#   ./install.sh pipx         # Python tools only
#   ./install.sh downloads    # Standalone binaries only
#   ./install.sh repos        # Git repos only
#   ./install.sh extract      # Extract archives only
#   ./install.sh aliases      # Shell aliases only
#   ./install.sh --dry-run    # Show what would be done without doing it
###############################################################################

# Exit on error, undefined vars — but NOT pipefail (breaks dpkg|grep checks)
set -eu

# ─── Config ──────────────────────────────────────────────────────────────────
TOOLS_DIR="$HOME/tools"
REPOS_DIR="$TOOLS_DIR/repos"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_TXT="$SCRIPT_DIR/tools.txt"
DRY_RUN=0

# Category directories (directly under ~/tools/)
CATEGORIES=(
    activedirectory
    enumeration
    privesc
    shells
    pivoting
    credentials
    coercion
    kerberos
    web
    gpo
)

# ─── Colors ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

# ─── Counters ────────────────────────────────────────────────────────────────
INSTALLED=0
SKIPPED=0
FAILED=0

# ─── Output helpers ──────────────────────────────────────────────────────────
info()    { echo -e "  ${BLUE}[*]${NC} $1"; }
success() { echo -e "  ${GREEN}[+]${NC} $1"; ((INSTALLED++)) || true; }
skip()    { echo -e "  ${DIM}[=] $1${NC}"; ((SKIPPED++)) || true; }
warn()    { echo -e "  ${YELLOW}[!]${NC} $1"; }
fail()    { echo -e "  ${RED}[-]${NC} $1"; ((FAILED++)) || true; }

banner() {
    echo -e "${GREEN}"
    cat << 'BANNER'
  ╔══════════════════════════════════════════════════════╗
  ║   ____              _              _____             ║
  ║  | __ )  ___  ___ (_) __ _ _   _ |_   _|___   ___  ║
  ║  |  _ \ / _ \/ _ \| |/ _` | | | |  | | / _ \ / _ \ ║
  ║  | |_) |  __/  __/| | (_| | |_| |  | || (_) | (_) |║
  ║  |____/ \___|\___|/ |\__,_|\__, |  |_| \___/ \___/ ║
  ║                |__/        |___/            lset    ║
  ║                                                     ║
  ║   Fresh VM Setup — OSEP / AD / Pentesting           ║
  ╚══════════════════════════════════════════════════════╝
BANNER
    echo -e "${NC}"
}

# ─── Preflight checks ───────────────────────────────────────────────────────
preflight() {
    # Check tools.txt exists
    if [[ ! -f "$TOOLS_TXT" ]]; then
        echo -e "${RED}[!] tools.txt not found at: $TOOLS_TXT${NC}"
        echo -e "${RED}    Make sure install.sh and tools.txt are in the same directory.${NC}"
        exit 1
    fi

    # Check distro
    if grep -qi "kali\|parrot" /etc/os-release 2>/dev/null; then
        info "Detected compatible distribution"
    else
        warn "This script is designed for Kali/Parrot Linux"
        read -rp "  Continue anyway? (y/n) " choice
        [[ "$choice" =~ ^[Yy]$ ]] || exit 1
    fi

    # Check required commands
    local missing=()
    for cmd in curl git unzip tar gunzip sudo; do
        if ! command -v "$cmd" &>/dev/null; then
            missing+=("$cmd")
        fi
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        warn "Missing required commands: ${missing[*]}"
        warn "Install them first: sudo apt-get install -y ${missing[*]}"
        exit 1
    fi

    # Check sudo access (non-interactive test)
    if ! sudo -n true 2>/dev/null; then
        info "sudo password will be required for APT installs"
        sudo -v || { warn "Cannot obtain sudo — APT installs may fail"; }
    fi
}

# ─── Directory setup ─────────────────────────────────────────────────────────
setup_dirs() {
    info "Setting up directory structure..."

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would create: $TOOLS_DIR/{${CATEGORIES[*]}} and $REPOS_DIR"
        return
    fi

    mkdir -p "$TOOLS_DIR" "$REPOS_DIR"
    for cat in "${CATEGORIES[@]}"; do
        mkdir -p "$TOOLS_DIR/$cat"
    done
    success "Directory structure ready at $TOOLS_DIR/"
}

# ─── Parse tools.txt ─────────────────────────────────────────────────────────
parse_section() {
    local section="$1"
    local in_section=0

    while IFS= read -r line || [[ -n "$line" ]]; do
        # Strip inline comments (but not URLs with #)
        if [[ ! "$line" =~ ^https?:// ]]; then
            line="${line%%#*}"
        fi
        # Trim leading/trailing whitespace
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" ]] && continue

        if [[ "$line" =~ ^\[.*\]$ ]]; then
            if [[ "$line" == "[$section]" ]]; then
                in_section=1
            else
                in_section=0
            fi
            continue
        fi

        [[ $in_section -eq 1 ]] && echo "$line"
    done < "$TOOLS_TXT"
}

# ─── APT packages ────────────────────────────────────────────────────────────
install_apt_packages() {
    echo
    echo -e "${CYAN}${BOLD}── APT Packages ──────────────────────────────────────────${NC}"

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would install these APT packages:"
        parse_section "apt" | while read -r pkg; do
            if dpkg -l "$pkg" 2>/dev/null | grep -q "^ii"; then
                echo -e "    ${DIM}$pkg (already installed)${NC}"
            else
                echo -e "    ${GREEN}$pkg${NC}"
            fi
        done
        return
    fi

    info "Updating package lists..."
    if ! sudo apt-get update -qq 2>/dev/null; then
        warn "apt-get update failed — some packages may not install"
    fi

    while IFS= read -r pkg; do
        [[ -z "$pkg" ]] && continue
        if dpkg -l "$pkg" 2>/dev/null | grep -q "^ii"; then
            skip "$pkg already installed"
        else
            info "Installing $pkg..."
            if sudo apt-get install -y -qq "$pkg" 2>/dev/null; then
                success "Installed $pkg"
            else
                fail "Failed to install $pkg (may not exist in repos)"
            fi
        fi
    done < <(parse_section "apt")
}

# ─── pipx tools ──────────────────────────────────────────────────────────────
install_pipx_tools() {
    echo
    echo -e "${CYAN}${BOLD}── Python Tools (pipx) ───────────────────────────────────${NC}"

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would install these via pipx:"
        parse_section "pipx" | while read -r pkg; do echo "    $pkg"; done
        return
    fi

    # Ensure pipx is available
    if ! command -v pipx &>/dev/null; then
        info "pipx not found, installing..."
        if ! sudo apt-get install -y -qq pipx 2>/dev/null; then
            if ! python3 -m pip install --user pipx 2>/dev/null; then
                fail "Cannot install pipx — skipping pipx section"
                return
            fi
        fi
        pipx ensurepath 2>/dev/null || true
        # Reload PATH so pipx-installed tools are found
        export PATH="$HOME/.local/bin:$PATH"
    fi

    while IFS= read -r pkg; do
        [[ -z "$pkg" ]] && continue
        if pipx list 2>/dev/null | grep -qi "package ${pkg}"; then
            skip "$pkg already installed via pipx"
        else
            info "Installing $pkg via pipx..."
            if pipx install "$pkg" 2>/dev/null; then
                success "Installed $pkg via pipx"
            else
                fail "Failed to install $pkg via pipx"
            fi
        fi
    done < <(parse_section "pipx")
}

# ─── Categorize filename into directory ──────────────────────────────────────
_categorize() {
    local name="${1,,}"  # lowercase for matching
    case "$name" in
        # Active Directory
        *powerview*|*sharphound*|*rubeus*|*certify*|*mimikatz*|*safetykatz*|\
        *whisker*|*powermad*|*bloodhound*|*invoke-dns*|*invoke-mimi*|\
        *invoke-sdprop*|*targetedkerberoast*|*invoke-sessionhunter*)
            echo "activedirectory" ;;
        # Privilege Escalation
        *godpotato*|*printspoofer*|*juicypotato*|*efspotato*|*fullpowers*|\
        *runascs*|*semanage*|*powerup*|*privesccheck*|*sharpup*)
            echo "privesc" ;;
        # Enumeration
        *linpeas*|*winpeas*|*lse.sh*|*linenum*|*pspy*|*deepce*|*seatbelt*)
            echo "enumeration" ;;
        # Shells
        nc64*|nc.exe|*invoke-powershell*)
            echo "shells" ;;
        # Pivoting
        *chisel*|*ligolo*)
            echo "pivoting" ;;
        # Credentials
        *lazagne*|*donpapi*)
            echo "credentials" ;;
        # Web
        *ysoserial*)
            echo "web" ;;
        # Coercion
        *petitpotam*|*spoolsample*)
            echo "coercion" ;;
        # Kerberos
        *kerbrute*|*krbrelayx*)
            echo "kerberos" ;;
        # GPO
        *sharpgpo*)
            echo "gpo" ;;
        # Default — put in tools root
        *)
            echo "" ;;
    esac
}

# ─── Standalone downloads ────────────────────────────────────────────────────
install_downloads() {
    echo
    echo -e "${CYAN}${BOLD}── Standalone Downloads ──────────────────────────────────${NC}"

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would download to $TOOLS_DIR/<category>/:"
        while IFS='|' read -r url filename _chmod_mode; do
            filename="${filename#"${filename%%[![:space:]]*}"}"
            filename="${filename%"${filename##*[![:space:]]}"}"
            [[ -z "$filename" ]] && continue
            local cat
            cat="$(_categorize "$filename")"
            local display_path="${cat:+$cat/}$filename"
            echo -e "    $display_path"
        done < <(parse_section "downloads")
        return
    fi

    while IFS='|' read -r url filename chmod_mode; do
        # Trim whitespace without xargs (safer for URLs)
        url="${url#"${url%%[![:space:]]*}"}"
        url="${url%"${url##*[![:space:]]}"}"
        filename="${filename#"${filename%%[![:space:]]*}"}"
        filename="${filename%"${filename##*[![:space:]]}"}"
        chmod_mode="${chmod_mode#"${chmod_mode%%[![:space:]]*}"}"
        chmod_mode="${chmod_mode%"${chmod_mode##*[![:space:]]}"}"

        [[ -z "$url" || -z "$filename" ]] && continue

        # Determine target directory
        local subdir
        subdir="$(_categorize "$filename")"
        local dest_dir="$TOOLS_DIR"
        [[ -n "$subdir" ]] && dest_dir="$TOOLS_DIR/$subdir"
        local dest="$dest_dir/$filename"

        if [[ -f "$dest" ]]; then
            skip "$filename"
        else
            info "Downloading $filename..."
            local curl_err
            if curl_err=$(curl -sL --fail --connect-timeout 15 --max-time 120 -o "$dest" "$url" 2>&1); then
                # Verify we didn't get an HTML error page
                # (skip text-based scripts — file misidentifies .ps1 with <# #> as HTML)
                if [[ ! "$filename" =~ \.(ps1|py|sh|cs|vbs|txt|jar)$ ]] && file "$dest" 2>/dev/null | grep -qi "HTML"; then
                    rm -f "$dest"
                    fail "$filename (got HTML error page instead of binary)"
                else
                    [[ -n "$chmod_mode" ]] && chmod "$chmod_mode" "$dest"
                    local display="${subdir:+$subdir/}$filename"
                    success "Downloaded $display"
                fi
            else
                rm -f "$dest"
                fail "Failed to download $filename${curl_err:+ ($curl_err)}"
            fi
        fi
    done < <(parse_section "downloads")
}

# ─── Git repos ───────────────────────────────────────────────────────────────
install_repos() {
    echo
    echo -e "${CYAN}${BOLD}── GitHub Repos ──────────────────────────────────────────${NC}"

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would clone to $REPOS_DIR/:"
        while IFS='|' read -r _url dir_name; do
            dir_name="${dir_name#"${dir_name%%[![:space:]]*}"}"
            dir_name="${dir_name%"${dir_name##*[![:space:]]}"}"
            echo "    $dir_name"
        done < <(parse_section "repos")
        return
    fi

    while IFS='|' read -r repo_url dir_name; do
        repo_url="${repo_url#"${repo_url%%[![:space:]]*}"}"
        repo_url="${repo_url%"${repo_url##*[![:space:]]}"}"
        dir_name="${dir_name#"${dir_name%%[![:space:]]*}"}"
        dir_name="${dir_name%"${dir_name##*[![:space:]]}"}"

        [[ -z "$repo_url" ]] && continue
        [[ -z "$dir_name" ]] && dir_name="$(basename "$repo_url" .git)"

        local dest="$REPOS_DIR/$dir_name"

        if [[ -d "$dest/.git" ]]; then
            info "$dir_name exists, pulling latest..."
            if git -C "$dest" pull --quiet 2>/dev/null; then
                skip "$dir_name (up to date)"
            else
                skip "$dir_name (pull failed, keeping existing)"
            fi
        elif [[ -d "$dest" ]]; then
            # Directory exists but isn't a git repo — skip
            skip "$dir_name (directory exists, not a git repo)"
        else
            info "Cloning $dir_name..."
            if git clone --depth 1 --quiet "$repo_url" "$dest" 2>/dev/null; then
                success "Cloned $dir_name"
            else
                fail "Failed to clone $dir_name"
            fi
        fi
    done < <(parse_section "repos")
}

# ─── Extract archives ────────────────────────────────────────────────────────
extract_archives() {
    echo
    echo -e "${CYAN}${BOLD}── Extracting Archives ──────────────────────────────────${NC}"

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would extract archives found in $TOOLS_DIR/"
        return
    fi

    local found=0

    # Process tar.gz FIRST (before .gz, since *.gz also matches *.tar.gz)
    while IFS= read -r archive; do
        found=1
        local dir base name
        dir="$(dirname "$archive")"
        base="$(basename "$archive")"
        name="${base%.tar.gz}"

        if [[ -d "$dir/$name" ]]; then
            skip "$base already extracted"
        else
            info "Extracting $base..."
            mkdir -p "$dir/$name"
            if tar -xzf "$archive" -C "$dir/$name" 2>/dev/null; then
                success "Extracted $base"
            else
                rm -rf "$dir/$name" 2>/dev/null || true
                fail "Failed to extract $base"
            fi
        fi
    done < <(find "$TOOLS_DIR" -maxdepth 3 -type f -name "*.tar.gz" 2>/dev/null)

    # Process .zip files
    while IFS= read -r archive; do
        found=1
        local dir base name
        dir="$(dirname "$archive")"
        base="$(basename "$archive")"
        name="${base%.zip}"

        if [[ -d "$dir/$name" ]]; then
            skip "$base already extracted"
        else
            info "Extracting $base..."
            mkdir -p "$dir/$name"
            if unzip -qo "$archive" -d "$dir/$name" 2>/dev/null; then
                success "Extracted $base"
            else
                rm -rf "$dir/$name" 2>/dev/null || true
                fail "Failed to extract $base"
            fi
        fi
    done < <(find "$TOOLS_DIR" -maxdepth 3 -type f -name "*.zip" 2>/dev/null)

    # Process standalone .gz files (NOT tar.gz — already handled above)
    while IFS= read -r archive; do
        # Skip tar.gz — already handled
        [[ "$archive" == *.tar.gz ]] && continue
        found=1
        local dir base name
        dir="$(dirname "$archive")"
        base="$(basename "$archive")"
        name="${base%.gz}"
        local out="$dir/$name"

        if [[ -f "$out" ]]; then
            skip "$base already extracted"
        else
            info "Extracting $base..."
            if gunzip -k "$archive" 2>/dev/null; then
                chmod +x "$out" 2>/dev/null || true
                success "Extracted $base"
            else
                fail "Failed to extract $base"
            fi
        fi
    done < <(find "$TOOLS_DIR" -maxdepth 3 -type f -name "*.gz" 2>/dev/null)

    [[ $found -eq 0 ]] && info "No archives to extract"
}

# ─── Aliases ─────────────────────────────────────────────────────────────────
setup_aliases() {
    echo
    echo -e "${CYAN}${BOLD}── Shell Aliases ─────────────────────────────────────────${NC}"

    # Use single quotes so paths are evaluated at shell-load time, not write time
    # This means $HOME expands when the user opens a new shell, not now
    local alias_block
    read -r -d '' alias_block << 'ALIASES' || true
# ── Beejay Toolset Aliases (auto-generated) ──
alias tools='cd $HOME/tools'
alias repos='cd $HOME/tools/repos'
alias serve='cd $HOME/tools && sudo python3 -m http.server 80'
alias serve8='cd $HOME/tools && python3 -m http.server 8000'
alias ad='cd $HOME/tools/activedirectory'
alias privesc='cd $HOME/tools/privesc'
alias enum='cd $HOME/tools/enumeration'
alias shells='cd $HOME/tools/shells'
alias pivot='cd $HOME/tools/pivoting'
alias creds='cd $HOME/tools/credentials'
# ── End Beejay Toolset ──
ALIASES

    local marker="# ── Beejay Toolset Aliases"

    if [[ $DRY_RUN -eq 1 ]]; then
        info "[DRY RUN] Would add aliases to .bashrc / .zshrc"
        return
    fi

    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        if [[ -f "$rc" ]]; then
            if grep -q "$marker" "$rc"; then
                # Remove old aliases and re-add (handles updates)
                local tmpfile
                tmpfile="$(mktemp)"
                sed "/$marker/,/# ── End Beejay Toolset/d" "$rc" > "$tmpfile"
                echo "$alias_block" >> "$tmpfile"
                mv "$tmpfile" "$rc"
                success "Updated aliases in $(basename "$rc")"
            else
                echo "$alias_block" >> "$rc"
                success "Added aliases to $(basename "$rc")"
            fi
        fi
    done
}

# ─── Summary ─────────────────────────────────────────────────────────────────
print_summary() {
    echo
    echo -e "${CYAN}${BOLD}── Summary ───────────────────────────────────────────────${NC}"
    echo
    echo -e "  ${GREEN}Installed:${NC} $INSTALLED"
    echo -e "  ${DIM}Skipped:${NC}   $SKIPPED"
    [[ $FAILED -gt 0 ]] && echo -e "  ${RED}Failed:${NC}    $FAILED"
    echo
    info "Directory layout:"
    echo -e "  ${BOLD}$TOOLS_DIR/${NC}"
    echo "  ├── activedirectory/  PowerView, Rubeus, Mimikatz, SharpHound, Certify"
    echo "  ├── enumeration/      linpeas, winPEAS, pspy, Seatbelt, SharpUp"
    echo "  ├── privesc/          GodPotato, PrintSpoofer, RunasCs, PowerUp"
    echo "  ├── shells/           nc.exe, Invoke-PowerShellTcp"
    echo "  ├── pivoting/         chisel, ligolo-ng"
    echo "  ├── credentials/      LaZagne, DonPAPI"
    echo "  ├── coercion/         PetitPotam, SpoolSample"
    echo "  ├── kerberos/         kerbrute, krbrelayx"
    echo "  ├── gpo/              SharpGPOAbuse"
    echo "  ├── web/              ysoserial"
    echo "  └── repos/            impacket, Certipy, nishang, ..."
    echo

    if [[ -n "${ZSH_VERSION:-}" ]]; then
        warn "Run: source ~/.zshrc"
    else
        warn "Run: source ~/.bashrc"
    fi
    echo
}

# ─── Main ────────────────────────────────────────────────────────────────────
main() {
    # Parse flags
    local section="all"
    for arg in "$@"; do
        case "$arg" in
            --dry-run) DRY_RUN=1 ;;
            -h|--help)
                echo "Usage: $0 [all|apt|pipx|downloads|repos|extract|aliases] [--dry-run]"
                echo
                echo "Sections:"
                echo "  all         Full install (default)"
                echo "  apt         APT packages only"
                echo "  pipx        Python tools via pipx"
                echo "  downloads   Standalone binaries"
                echo "  repos       Git repos"
                echo "  extract     Extract downloaded archives"
                echo "  aliases     Shell aliases"
                echo
                echo "Flags:"
                echo "  --dry-run   Show what would be done without doing it"
                echo "  --help      Show this help"
                exit 0
                ;;
            *)  section="$arg" ;;
        esac
    done

    banner

    [[ $DRY_RUN -eq 1 ]] && echo -e "  ${YELLOW}${BOLD}DRY RUN MODE — nothing will be modified${NC}\n"

    preflight
    setup_dirs

    case "$section" in
        all)
            install_apt_packages
            install_pipx_tools
            install_downloads
            install_repos
            extract_archives
            setup_aliases
            ;;
        apt)       install_apt_packages ;;
        pipx)      install_pipx_tools ;;
        downloads) install_downloads ;;
        repos)     install_repos ;;
        extract)   extract_archives ;;
        aliases)   setup_aliases ;;
        *)
            echo "Unknown section: $section"
            echo "Usage: $0 [all|apt|pipx|downloads|repos|extract|aliases] [--dry-run]"
            exit 1
            ;;
    esac

    print_summary
}

main "$@"
