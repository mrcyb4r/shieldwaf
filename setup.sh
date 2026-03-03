#!/bin/bash
# ╔══════════════════════════════════════════════════════════════╗
# ║              ShieldWAF — Auto Setup Script                   ║
# ║     Custom WAF deployment based on SafeLine CE               ║
# ║     Author  : YOUR_NAME                                      ║
# ║     GitHub  : https://github.com/YOUR_USERNAME/shieldwaf     ║
# ║     Version : 1.0.0                                          ║
# ╚══════════════════════════════════════════════════════════════╝

set -e

# ── Colors ────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

# ── Config ────────────────────────────────────────────────────
INSTALL_DIR="/data/shieldwaf"
DEFAULT_MGT_PORT=9443
DEFAULT_HTTP_PORT=80
DEFAULT_HTTPS_PORT=443
SUBNET_PREFIX="172.22.222"

# ── Banner ────────────────────────────────────────────────────
print_banner() {
  echo ""
  echo -e "${CYAN}${BOLD}"
  echo "  ███████╗██╗  ██╗██╗███████╗██╗     ██████╗      ██╗    ██╗ █████╗ ███████╗"
  echo "  ██╔════╝██║  ██║██║██╔════╝██║     ██╔══██╗    ██╔╝    ██║██╔══██╗██╔════╝"
  echo "  ███████╗███████║██║█████╗  ██║     ██║  ██║   ██╔╝     ██║███████║█████╗  "
  echo "  ╚════██║██╔══██║██║██╔══╝  ██║     ██║  ██║  ██╔╝      ╚═╝██╔══██║██╔══╝  "
  echo "  ███████║██║  ██║██║███████╗███████╗██████╔╝ ██╔╝        ██╗██║  ██║██║     "
  echo "  ╚══════╝╚═╝  ╚═╝╚═╝╚══════╝╚══════╝╚═════╝  ╚═╝         ╚═╝╚═╝  ╚═╝╚═╝     "
  echo -e "${RESET}"
  echo -e "  ${BOLD}ShieldWAF${RESET} — Web Application Firewall (Based on SafeLine CE)"
  echo -e "  ${CYAN}https://github.com/YOUR_USERNAME/shieldwaf${RESET}"
  echo ""
}

# ── Log helpers ───────────────────────────────────────────────
info()    { echo -e "${CYAN}[INFO]${RESET}  $1"; }
success() { echo -e "${GREEN}[OK]${RESET}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${RESET}  $1"; }
error()   { echo -e "${RED}[ERROR]${RESET} $1"; exit 1; }
step()    { echo -e "\n${BOLD}${CYAN}► $1${RESET}"; }

# ── Check root ────────────────────────────────────────────────
check_root() {
  step "Checking permissions"
  if [[ $EUID -ne 0 ]]; then
    error "Please run as root: sudo bash setup.sh"
  fi
  success "Running as root"
}

# ── Check OS ──────────────────────────────────────────────────
check_os() {
  step "Checking OS compatibility"
  if [[ "$(uname)" != "Linux" ]]; then
    error "ShieldWAF requires Linux. macOS/Windows not supported."
  fi
  ARCH=$(uname -m)
  if [[ "$ARCH" != "x86_64" && "$ARCH" != "aarch64" ]]; then
    error "Unsupported architecture: $ARCH (need x86_64 or aarch64)"
  fi
  success "OS: Linux ($ARCH)"
}

# ── Check Docker ──────────────────────────────────────────────
check_docker() {
  step "Checking Docker"

  if ! command -v docker &>/dev/null; then
    warn "Docker not found. Installing..."
    curl -fsSL https://get.docker.com | bash
    success "Docker installed"
  else
    DOCKER_VER=$(docker version --format '{{.Server.Version}}' 2>/dev/null)
    success "Docker found: v${DOCKER_VER}"
  fi

  if ! docker compose version &>/dev/null; then
    error "Docker Compose v2 required. Please upgrade Docker."
  fi
  COMPOSE_VER=$(docker compose version --short)
  success "Docker Compose: v${COMPOSE_VER}"
}

# ── Check ports ───────────────────────────────────────────────
check_ports() {
  step "Checking required ports"
  for port in $DEFAULT_MGT_PORT $DEFAULT_HTTP_PORT $DEFAULT_HTTPS_PORT; do
    if ss -tlnp 2>/dev/null | grep -q ":${port} " ; then
      warn "Port $port is in use — it will be overridden by ShieldWAF"
    else
      success "Port $port is free"
    fi
  done
}

# ── Generate password ─────────────────────────────────────────
generate_password() {
  cat /dev/urandom | tr -dc 'A-Za-z0-9@#$%' | fold -w 20 | head -n 1
}

# ── Setup directories ─────────────────────────────────────────
setup_dirs() {
  step "Creating ShieldWAF directories at ${INSTALL_DIR}"
  mkdir -p "${INSTALL_DIR}"/{resources/{postgres/data,mgt,detector,mario,sock},logs/nginx}
  success "Directories created at ${INSTALL_DIR}"
}

# ── Create .env ───────────────────────────────────────────────
setup_env() {
  step "Generating .env configuration"

  DB_PASS=$(generate_password)

  cat > "${INSTALL_DIR}/.env" <<EOF
# ShieldWAF Environment Configuration
# Generated: $(date)
# DO NOT COMMIT THIS FILE TO GIT

SAFELINE_DIR=${INSTALL_DIR}
IMAGE_TAG=latest
IMAGE_PREFIX=chaitin
ARCH_SUFFIX=$([ "$(uname -m)" = "aarch64" ] && echo "-arm" || echo "")
REGION=-g
RELEASE=
SUBNET_PREFIX=${SUBNET_PREFIX}

# Ports
MGT_PORT=${DEFAULT_MGT_PORT}
HTTP_PORT=${DEFAULT_HTTP_PORT}
HTTPS_PORT=${DEFAULT_HTTPS_PORT}

# Database (auto-generated — do not change after first run)
POSTGRES_PASSWORD=${DB_PASS}
EOF

  success ".env created with secure auto-generated password"
}

# ── Copy compose.yaml ─────────────────────────────────────────
setup_compose() {
  step "Setting up compose.yaml"
  cp "$(dirname "$0")/compose.yaml" "${INSTALL_DIR}/compose.yaml"
  success "compose.yaml copied"
}

# ── Start services ────────────────────────────────────────────
start_services() {
  step "Starting ShieldWAF services"
  cd "${INSTALL_DIR}"
  docker compose pull
  docker compose up -d
  success "All services started"
}

# ── Get admin credentials ─────────────────────────────────────
get_credentials() {
  step "Retrieving admin credentials"
  echo ""
  info "Waiting for services to initialize (30s)..."
  sleep 30

  echo ""
  echo -e "${BOLD}${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo -e "${BOLD}${GREEN}  ✅  ShieldWAF is Ready!${RESET}"
  echo -e "${BOLD}${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo ""
  echo -e "  🌐  Dashboard : ${CYAN}https://$(hostname -I | awk '{print $1}'):${DEFAULT_MGT_PORT}${RESET}"
  echo ""
  echo -e "  🔑  Admin credentials:"
  docker exec shieldwaf-mgt /app/mgt-cli reset-admin --once 2>/dev/null || \
    echo -e "     ${YELLOW}Run: docker exec shieldwaf-mgt /app/mgt-cli reset-admin --once${RESET}"
  echo ""
  echo -e "  📜  Add a website: ${CYAN}bash scripts/add-website.sh${RESET}"
  echo -e "  📊  View logs    : ${CYAN}docker compose -f ${INSTALL_DIR}/compose.yaml logs -f${RESET}"
  echo ""
  echo -e "${BOLD}${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
}

# ── Main ──────────────────────────────────────────────────────
main() {
  print_banner
  check_root
  check_os
  check_docker
  check_ports
  setup_dirs
  setup_env
  setup_compose
  start_services
  get_credentials
}

main "$@"
