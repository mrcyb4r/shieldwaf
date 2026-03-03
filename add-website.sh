#!/bin/bash
# ╔══════════════════════════════════════════════════════╗
# ║      ShieldWAF — Add Website to Protect              ║
# ║  This script adds a new site to SafeLine WAF         ║
# ║  so it gets filtered for attacks automatically       ║
# ╚══════════════════════════════════════════════════════╝
#
# Usage:
#   bash scripts/add-website.sh
#
# Or with arguments (for automation/CI):
#   bash scripts/add-website.sh --domain mysite.com --backend http://localhost:3000 --token YOUR_API_TOKEN

set -e

# ── Colors ────────────────────────────────────────────────────
GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; BOLD='\033[1m'; RESET='\033[0m'

info()    { echo -e "${CYAN}[INFO]${RESET}  $1"; }
success() { echo -e "${GREEN}[✓]${RESET}    $1"; }
warn()    { echo -e "${YELLOW}[!]${RESET}    $1"; }
error()   { echo -e "${RED}[✗]${RESET}    $1"; exit 1; }

# ── Parse arguments ───────────────────────────────────────────
DOMAIN=""
BACKEND=""
API_TOKEN=""
SHIELDWAF_URL="https://localhost:9443"

while [[ "$#" -gt 0 ]]; do
  case $1 in
    --domain)   DOMAIN="$2";    shift ;;
    --backend)  BACKEND="$2";   shift ;;
    --token)    API_TOKEN="$2"; shift ;;
    --url)      SHIELDWAF_URL="$2"; shift ;;
    *) echo "Unknown: $1" ;;
  esac
  shift
done

# ── Banner ────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}${CYAN}┌─────────────────────────────────────────┐"
echo -e "│   ShieldWAF — Add Website to Protect    │"
echo -e "└─────────────────────────────────────────┘${RESET}"
echo ""

# ── Interactive prompts (if not passed as args) ───────────────
if [[ -z "$API_TOKEN" ]]; then
  echo -e "${BOLD}Step 1:${RESET} Get your API Token"
  echo -e "  → Open ${CYAN}${SHIELDWAF_URL}${RESET}"
  echo -e "  → Go to ${BOLD}Settings → API Token → Create Token${RESET}"
  echo ""
  read -rp "  Paste your API Token here: " API_TOKEN
fi

if [[ -z "$DOMAIN" ]]; then
  echo ""
  echo -e "${BOLD}Step 2:${RESET} Enter your website domain"
  echo -e "  ${YELLOW}Example: mywebsite.com  OR  192.168.1.100${RESET}"
  read -rp "  Domain or IP: " DOMAIN
fi

if [[ -z "$BACKEND" ]]; then
  echo ""
  echo -e "${BOLD}Step 3:${RESET} Enter your backend server address"
  echo -e "  ${YELLOW}This is where your actual website is running${RESET}"
  echo -e "  Examples:"
  echo -e "    http://localhost:3000   (Node.js/React)"
  echo -e "    http://localhost:8000   (Django/Flask)"
  echo -e "    http://localhost:80     (Apache/Nginx)"
  echo -e "    http://192.168.1.50:80  (Another server)"
  read -rp "  Backend URL: " BACKEND
fi

# ── Validate inputs ───────────────────────────────────────────
echo ""
info "Configuration:"
echo -e "  Domain  : ${BOLD}${DOMAIN}${RESET}"
echo -e "  Backend : ${BOLD}${BACKEND}${RESET}"
echo -e "  WAF URL : ${BOLD}${SHIELDWAF_URL}${RESET}"
echo ""
read -rp "Proceed? (y/N): " CONFIRM
[[ "$CONFIRM" != "y" && "$CONFIRM" != "Y" ]] && { warn "Cancelled."; exit 0; }

# ── Call SafeLine API to add site ─────────────────────────────
echo ""
info "Adding ${DOMAIN} to ShieldWAF..."

RESPONSE=$(curl -sk \
  -X POST \
  "${SHIELDWAF_URL}/api/open/v1/website" \
  -H "Content-Type: application/json" \
  -H "X-SLCE-API-TOKEN: ${API_TOKEN}" \
  -d "{
    \"type\": 1,
    \"domain\": \"${DOMAIN}\",
    \"ports\": [
      {\"port\": 80, \"proto\": \"http\"},
      {\"port\": 443, \"proto\": \"https\"}
    ],
    \"upstream\": \"${BACKEND}\"
  }")

# ── Check response ────────────────────────────────────────────
if echo "$RESPONSE" | grep -q '"err":null' 2>/dev/null || echo "$RESPONSE" | grep -q '"id"' 2>/dev/null; then
  echo ""
  echo -e "${GREEN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo -e "${GREEN}${BOLD}  ✅  Website added successfully!${RESET}"
  echo -e "${GREEN}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo ""
  success "Domain  : ${DOMAIN}"
  success "Backend : ${BACKEND}"
  echo ""
  echo -e "  ${BOLD}Next steps:${RESET}"
  echo -e "  1. Point your domain DNS → this server's IP"
  echo -e "  2. All traffic will now flow through ShieldWAF first"
  echo -e "  3. View attack logs → ${CYAN}${SHIELDWAF_URL}${RESET}"
  echo ""
else
  warn "Response from API:"
  echo "$RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$RESPONSE"
  echo ""
  error "Failed to add website. Check your API token and WAF URL."
fi
