#!/bin/bash

###############################################################################
# Beejay Toolset Installer
# Fresh Kali/Parrot VM quick setup — downloads, installs, and organizes
# everything needed for OSEP / AD pentesting from a single script.
###############################################################################

set -euo pipefail

# ─── Config ──────────────────────────────────────────────────────────────────
TOOLS_DIR="$HOME/tools"
DOWNLOAD_DIR="$TOOLS_DIR/bin"
REPOS_DIR="$TOOLS_DIR/repos"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_TXT="$SCRIPT_DIR/tools.txt"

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
info()    { echo -e "${BLUE}[*]${NC} $1"; }
success() { echo -e "${GREEN}[+]${NC} $1"; ((INSTALLED++)) || true; }
skip()    { echo -e "${DIM}[=]${NC} $1"; ((SKIPPED++)) || true; }
warn()    { echo -e "${YELLOW}[!]${NC} $1"; }
fail()    { echo -e "${RED}[-]${NC} $1"; ((FAILED++)) || true; }

banner() {
    echo -e "${GREEN}"
    echo '  ╔══════════════════════════════════════════════════════╗'
    echo '  ║   ____              _              _____            ║'
    echo '  ║  | __ )  ___  ___ (_) __ _ _   _ |_   _|___   ___ ║'
    echo '  ║  |  _ \ / _ \/ _ \| |/ _` | | | |  | | / _ \ / _ \║'
    echo '  ║  | |_) |  __/  __/| | (_| | |_| |  | || (_) | (_) ║'
    echo '  ║  |____/ \___|\___|/ |\__,_|\__, |  |_| \___/ \___/║'
    echo '  ║                |__/        |___/           lset    ║'
    echo '  ║                                                    ║'
    echo '  ║   Fresh VM Setup — OSEP / AD / Pentesting          ║'
    echo '  ╚══════════════════════════════════════════════════════╝'
    echo -e "${NC}"
}

# ─── Distro check ────────────────────────────────────────────────────────────
check_distro() {
    if grep -qi "kali\|parrot" /etc/os-release 2>/dev/null; then
        success "Detected compatible distribution"
    else
        warn "This script is designed for Kali/Parrot Linux"
        read -rp "Continue anyway? (y/n) " choice
        [[ "$choice" =~ ^[Yy]$ ]] || exit 1
    fi
}

# ─── Directory setup ─────────────────────────────────────────────────────────
setup_dirs() {
    info "Setting up directories..."
    mkdir -p "$TOOLS_DIR" "$DOWNLOAD_DIR" "$REPOS_DIR"
    mkdir -p "$DOWNLOAD_DIR"/{ad,privesc,enum,shells,pivot,creds,web,coercion,kerberos,gpo}
    success "Directory structure ready: $TOOLS_DIR"
}

# ─── Parse tools.txt ─────────────────────────────────────────────────────────
parse_section() {
    # Parse a section from tools.txt, returns lines between [section] and next [section]
    local section="$1"
    local in_section=0

    while IFS= read -r line; do
        # Strip comments and whitespace
        line="${line%%#*}"
        line="$(echo -e "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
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

    info "Updating package lists..."
    sudo apt-get update -qq 2>/dev/null

    while IFS= read -r pkg; do
        if dpkg -l "$pkg" 2>/dev/null | grep -q "^ii"; then
            skip "$pkg already installed"
        else
            info "Installing $pkg..."
            if sudo apt-get install -y -qq "$pkg" 2>/dev/null; then
                success "$pkg installed"
            else
                fail "Failed to install $pkg"
            fi
        fi
    done < <(parse_section "apt")
}

# ─── pipx tools ──────────────────────────────────────────────────────────────
install_pipx_tools() {
    echo
    echo -e "${CYAN}${BOLD}── Python Tools (pipx) ───────────────────────────────────${NC}"

    # Ensure pipx is available
    if ! command -v pipx &>/dev/null; then
        info "Installing pipx..."
        sudo apt-get install -y -qq pipx 2>/dev/null || pip install --user pipx
        pipx ensurepath 2>/dev/null || true
    fi

    while IFS= read -r pkg; do
        if pipx list 2>/dev/null | grep -qi "package $pkg"; then
            skip "$pkg already installed via pipx"
        else
            info "Installing $pkg via pipx..."
            if pipx install "$pkg" 2>/dev/null; then
                success "$pkg installed via pipx"
            else
                fail "Failed to install $pkg via pipx"
            fi
        fi
    done < <(parse_section "pipx")
}

# ─── Standalone downloads ────────────────────────────────────────────────────
install_downloads() {
    echo
    echo -e "${CYAN}${BOLD}── Standalone Downloads ──────────────────────────────────${NC}"

    while IFS='|' read -r url filename chmod_mode; do
        # Trim whitespace
        url="$(echo "$url" | xargs)"
        filename="$(echo "$filename" | xargs)"
        chmod_mode="$(echo "$chmod_mode" | xargs)"

        [[ -z "$url" || -z "$filename" ]] && continue

        # Categorize into subdirectory
        local subdir
        subdir="$(_categorize "$filename")"
        local dest="$DOWNLOAD_DIR/$subdir/$filename"

        if [[ -f "$dest" ]]; then
            skip "$filename already exists"
        else
            info "Downloading $filename..."
            if curl -sL --fail --connect-timeout 10 --max-time 60 -o "$dest" "$url"; then
                [[ -n "$chmod_mode" ]] && chmod "$chmod_mode" "$dest"
                success "Downloaded $filename -> bin/$subdir/"
            else
                rm -f "$dest"
                fail "Failed to download $filename"
            fi
        fi
    done < <(parse_section "downloads")
}

# ─── Categorize downloads into subdirs ───────────────────────────────────────
_categorize() {
    local name="${1,,}"  # lowercase
    case "$name" in
        *powerview*|*sharphound*|*rubeus*|*certify*|*mimikatz*|*safetykatz*|*whisker*|*powermad*|*bloodhound*|*invoke-dns*|*invoke-mimi*|*invoke-sdprop*|*targetedkerberoast*)
            echo "ad" ;;
        *godpotato*|*printspoofer*|*juicypotato*|*efspotato*|*fullpowers*|*runascs*|*semanage*|*powerup*|*privesccheck*|*sharpup*)
            echo "privesc" ;;
        *linpeas*|*winpeas*|*lse*|*linenum*|*pspy*|*deepce*|*seatbelt*)
            echo "enum" ;;
        *nc64*|*nc.exe*|*invoke-powershell*|*nishang*)
            echo "shells" ;;
        *chisel*|*ligolo*)
            echo "pivot" ;;
        *lazagne*|*donpapi*)
            echo "creds" ;;
        *ysoserial*)
            echo "web" ;;
        *petitpotam*|*spoolsample*|*ms-rprn*|*wspcoerce*)
            echo "coercion" ;;
        *kerbrute*|*krbrelayx*)
            echo "kerberos" ;;
        *sharpgpo*|*gpoddity*)
            echo "gpo" ;;
        *)
            echo "." ;;
    esac
}

# ─── Git repos ───────────────────────────────────────────────────────────────
install_repos() {
    echo
    echo -e "${CYAN}${BOLD}── GitHub Repos ──────────────────────────────────────────${NC}"

    while IFS='|' read -r repo_url dir_name; do
        repo_url="$(echo "$repo_url" | xargs)"
        dir_name="$(echo "$dir_name" | xargs)"

        [[ -z "$repo_url" ]] && continue
        [[ -z "$dir_name" ]] && dir_name="$(basename "$repo_url" .git)"

        local dest="$REPOS_DIR/$dir_name"

        if [[ -d "$dest" ]]; then
            info "$dir_name exists, pulling latest..."
            if git -C "$dest" pull --quiet 2>/dev/null; then
                skip "$dir_name updated"
            else
                skip "$dir_name (pull failed, keeping existing)"
            fi
        else
            info "Cloning $dir_name..."
            if git clone --quiet "$repo_url" "$dest" 2>/dev/null; then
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

    # Find and extract zip/gz/tar.gz files in the download dir
    while IFS= read -r archive; do
        local dir
        dir="$(dirname "$archive")"
        local base
        base="$(basename "$archive")"
        local name="${base%.*}"

        case "$base" in
            *.tar.gz)
                name="${base%.tar.gz}"
                if [[ ! -d "$dir/$name" ]]; then
                    info "Extracting $base..."
                    mkdir -p "$dir/$name"
                    tar -xzf "$archive" -C "$dir/$name" 2>/dev/null && success "Extracted $base" || fail "Failed to extract $base"
                else
                    skip "$base already extracted"
                fi
                ;;
            *.zip)
                if [[ ! -d "$dir/$name" ]]; then
                    info "Extracting $base..."
                    mkdir -p "$dir/$name"
                    unzip -qo "$archive" -d "$dir/$name" 2>/dev/null && success "Extracted $base" || fail "Failed to extract $base"
                else
                    skip "$base already extracted"
                fi
                ;;
            *.gz)
                local out="$dir/$name"
                if [[ ! -f "$out" ]]; then
                    info "Extracting $base..."
                    gunzip -k "$archive" 2>/dev/null && chmod +x "$out" 2>/dev/null && success "Extracted $base" || fail "Failed to extract $base"
                else
                    skip "$base already extracted"
                fi
                ;;
        esac
    done < <(find "$DOWNLOAD_DIR" -type f \( -name "*.zip" -o -name "*.gz" -o -name "*.tar.gz" \) 2>/dev/null)
}

# ─── Aliases ─────────────────────────────────────────────────────────────────
setup_aliases() {
    echo
    echo -e "${CYAN}${BOLD}── Shell Aliases ─────────────────────────────────────────${NC}"

    local alias_block
    alias_block="
# ── Beejay Toolset Aliases (auto-generated) ──
alias tools='cd $TOOLS_DIR'
alias bins='cd $DOWNLOAD_DIR'
alias repos='cd $REPOS_DIR'
alias serve='cd $DOWNLOAD_DIR && sudo python3 -m http.server 80'
alias serve8='cd $DOWNLOAD_DIR && python3 -m http.server 8000'
alias ad='cd $DOWNLOAD_DIR/ad'
alias privesc='cd $DOWNLOAD_DIR/privesc'
alias enum='cd $DOWNLOAD_DIR/enum'
alias shells='cd $DOWNLOAD_DIR/shells'
alias pivot='cd $DOWNLOAD_DIR/pivot'
# ── End Beejay Toolset ──"

    local marker="# ── Beejay Toolset Aliases"

    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        if [[ -f "$rc" ]]; then
            if grep -q "$marker" "$rc"; then
                skip "Aliases already in $(basename "$rc")"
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
    echo -e "  ${GREEN}Installed:${NC} $INSTALLED"
    echo -e "  ${DIM}Skipped:${NC}   $SKIPPED"
    [[ $FAILED -gt 0 ]] && echo -e "  ${RED}Failed:${NC}    $FAILED"
    echo
    echo -e "  ${BOLD}Tools:${NC}       $TOOLS_DIR"
    echo -e "  ${BOLD}Binaries:${NC}    $DOWNLOAD_DIR"
    echo -e "  ${BOLD}Repos:${NC}       $REPOS_DIR"
    echo

    # Directory tree
    info "Directory layout:"
    echo "  $TOOLS_DIR/"
    echo "  ├── bin/"
    echo "  │   ├── ad/          (PowerView, Rubeus, Mimikatz, SharpHound, ...)"
    echo "  │   ├── privesc/     (GodPotato, PrintSpoofer, RunasCs, ...)"
    echo "  │   ├── enum/        (linpeas, winPEAS, pspy, Seatbelt, ...)"
    echo "  │   ├── shells/      (nc.exe, Invoke-PowerShellTcp, ...)"
    echo "  │   ├── pivot/       (chisel, ligolo-ng, ...)"
    echo "  │   ├── creds/       (LaZagne, DonPAPI, ...)"
    echo "  │   ├── coercion/    (PetitPotam, SpoolSample, ...)"
    echo "  │   ├── kerberos/    (kerbrute, krbrelayx, ...)"
    echo "  │   ├── gpo/         (SharpGPOAbuse, ...)"
    echo "  │   └── web/         (ysoserial, ...)"
    echo "  └── repos/           (impacket, Certipy, nishang, ...)"
    echo

    if [[ -n "${ZSH_VERSION:-}" ]]; then
        warn "Run: source ~/.zshrc"
    else
        warn "Run: source ~/.bashrc"
    fi
}

# ─── Main ────────────────────────────────────────────────────────────────────
main() {
    banner

    # Allow running individual sections
    local section="${1:-all}"

    check_distro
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
            echo "Usage: $0 [all|apt|pipx|downloads|repos|extract|aliases]"
            exit 1
            ;;
    esac

    print_summary
}

main "$@"
