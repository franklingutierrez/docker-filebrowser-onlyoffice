#!/bin/bash
# ============================================================
#  install.sh — Despliegue automatizado
#  Filebrowser + OnlyOffice Document Server
#  Adaptado para servidor 192.168.201.250
#  Puertos: Filebrowser=8200 | OnlyOffice=8443
# ============================================================

set -e

# --- Colores ---
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

print_step()  { echo -e "\n${CYAN}[PASO]${NC} $1"; }
print_ok()    { echo -e "${GREEN}  ✔ $1${NC}"; }
print_warn()  { echo -e "${YELLOW}  ⚠ $1${NC}"; }
print_error() { echo -e "${RED}  ✘ $1${NC}"; }

# --- Verificar que Docker esté instalado ---
print_step "Verificando requisitos..."

if ! command -v docker &> /dev/null; then
    print_error "Docker no está instalado. Instálalo primero."
    exit 1
fi
print_ok "Docker encontrado: $(docker --version | head -1)"

if ! docker compose version &> /dev/null; then
    print_error "Docker Compose no está disponible."
    exit 1
fi
print_ok "Docker Compose encontrado"

# --- Verificar puertos disponibles ---
print_step "Verificando que los puertos 8200 y 8443 estén libres..."

check_port() {
    if ss -tlnp 2>/dev/null | grep -q ":$1 " || netstat -tlnp 2>/dev/null | grep -q ":$1 "; then
        print_error "El puerto $1 ya está en uso. Libéralo antes de continuar."
        exit 1
    fi
    print_ok "Puerto $1 disponible"
}

check_port 8200
check_port 8443

# --- Directorio de instalación ---
INSTALL_DIR="$(cd "$(dirname "$0")" && pwd)"
print_step "Directorio de instalación: $INSTALL_DIR"

# --- Crear carpetas necesarias ---
print_step "Creando estructura de carpetas..."

for dir in documents movies photos data; do
    mkdir -p "$INSTALL_DIR/$dir"
    print_ok "Carpeta: $dir/"
done

# --- Verificar archivos de configuración ---
print_step "Verificando archivos de configuración..."

if [ ! -f "$INSTALL_DIR/compose.yml" ]; then
    print_error "No se encontró compose.yml en $INSTALL_DIR"
    exit 1
fi
print_ok "compose.yml encontrado"

if [ ! -f "$INSTALL_DIR/config.yaml" ]; then
    print_error "No se encontró config.yaml en $INSTALL_DIR"
    exit 1
fi
print_ok "config.yaml encontrado"

# --- Detener contenedores previos si existen ---
print_step "Deteniendo contenedores previos (si existen)..."
cd "$INSTALL_DIR"
docker compose down 2>/dev/null && print_ok "Contenedores anteriores detenidos" || print_ok "No había contenedores previos"

# --- Descargar imágenes ---
print_step "Descargando imágenes Docker (puede tardar unos minutos)..."
docker compose pull
print_ok "Imágenes descargadas"

# --- Levantar servicios ---
print_step "Iniciando servicios..."
docker compose up -d
print_ok "Contenedores iniciados"

# --- Esperar a que OnlyOffice esté listo ---
print_step "Esperando a que OnlyOffice esté listo (puede tardar 1-2 minutos)..."
MAX_WAIT=180
ELAPSED=0

while [ $ELAPSED -lt $MAX_WAIT ]; do
    if docker inspect --format='{{.State.Health.Status}}' onlyoffice-file 2>/dev/null | grep -q "healthy"; then
        print_ok "OnlyOffice está listo"
        break
    fi
    sleep 5
    ELAPSED=$((ELAPSED + 5))
    echo -ne "  Esperando... ${ELAPSED}s / ${MAX_WAIT}s\r"
done

if [ $ELAPSED -ge $MAX_WAIT ]; then
    print_warn "OnlyOffice aún no responde. Puede necesitar más tiempo."
    print_warn "Verifica con: docker logs onlyoffice-file"
fi

# --- Verificar estado de los contenedores ---
print_step "Estado de los contenedores:"
echo ""
docker compose ps
echo ""

# --- Detectar IP del servidor ---
SERVER_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
if [ -z "$SERVER_IP" ]; then
    SERVER_IP="TU_IP"
fi

# --- Resumen final ---
echo ""
echo -e "${GREEN}============================================================${NC}"
echo -e "${GREEN}  INSTALACIÓN COMPLETADA${NC}"
echo -e "${GREEN}============================================================${NC}"
echo ""
echo -e "  ${CYAN}FileBrowser:${NC}  http://${SERVER_IP}:8200"
echo -e "  ${CYAN}OnlyOffice:${NC}   http://${SERVER_IP}:8443"
echo ""
echo -e "  ${YELLOW}Credenciales por defecto:${NC}"
echo -e "  Usuario:    admin"
echo -e "  Contraseña: admin"
echo ""
echo -e "  ${RED}⚠ IMPORTANTE: Cambia la contraseña después del primer acceso${NC}"
echo -e "  ${RED}⚠ En producción, genera un nuevo JWT: openssl rand -hex 32${NC}"
echo ""
