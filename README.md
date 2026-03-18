# Filebrowser + OnlyOffice Document Server (Docker)
<img width="1420" height="717" alt="image" src="https://github.com/user-attachments/assets/446b77df-0929-4508-9fda-010b5f5042d2" />

Despliegue de **Filebrowser** integrado con **OnlyOffice Document Server** mediante Docker Compose, adaptado para servidores donde los puertos 80 y 8080 ya están en uso.

---

## Descripción

| Componente | Función |
|------------|---------|
| **Filebrowser** | Gestor de archivos web con soporte multimedia |
| **OnlyOffice** | Editor colaborativo de documentos Office (DOCX, XLSX, PPTX) |
| **JWT compartido** | Comunicación segura entre ambos servicios |

---

## Estructura del proyecto

```
docker-filebrowser_onlyoffice/
├── compose.yml          # Definición de servicios Docker
├── config.yaml          # Configuración de Filebrowser
├── install.sh           # Script de instalación automatizada
├── README.md            # Esta documentación
├── documents/           # Carpeta de documentos (compartida)
├── movies/              # Carpeta de vídeos
├── photos/              # Carpeta de fotos
└── data/                # Base de datos de Filebrowser
```

---

## Puertos utilizados

| Servicio | Puerto host | Puerto contenedor | URL de acceso |
|----------|-------------|-------------------|---------------|
| Filebrowser | **8200** | 80 | `http://IP_SERVIDOR:8200` |
| OnlyOffice | **8443** | 80 | `http://IP_SERVIDOR:8443` |

> Los puertos 80 y 8080 no se utilizan para evitar conflictos con otros servicios.

---

## Requisitos previos

- Docker Engine 20.10+
- Docker Compose v2+
- Mínimo 2 GB de RAM disponible (OnlyOffice es exigente)
- Puertos 8200 y 8443 libres

---

## Instalación

### Opción A: Script automatizado (recomendado)

```bash
# Clonar o copiar los archivos al servidor
cd /ruta/donde/están/los/archivos

# Dar permisos de ejecución
chmod +x install.sh

# Ejecutar el instalador
sudo ./install.sh
```

El script verifica requisitos, crea carpetas, descarga imágenes e inicia los servicios automáticamente.

### Opción B: Instalación manual

```bash
# 1. Crear carpetas necesarias
mkdir -p documents movies photos data

# 2. Descargar imágenes
docker compose pull

# 3. Iniciar servicios
docker compose up -d

# 4. Verificar estado
docker compose ps
```

---

## Configuración

### compose.yml — Puntos clave

```yaml
services:
  filebrowser:
    ports:
      - "8200:80"               # Puerto externo 8200
    volumes:
      # IMPORTANTE: El config se monta en /home/filebrowser/data/
      - ./config.yaml:/home/filebrowser/data/config.yaml
    depends_on:
      onlyoffice:
        condition: service_healthy  # Espera a que OnlyOffice esté listo

  onlyoffice:
    ports:
      - "8443:80"               # Puerto externo 8443
    healthcheck:                # Verificación de salud
      test: ["CMD", "curl", "-f", "http://localhost/healthcheck"]
```

### config.yaml — Puntos clave

```yaml
integrations:
  office:
    # IMPORTANTE: Usar la IP real del servidor, NO localhost
    url: "http://192.168.201.250:8443"
    secret: 066a60a2e469df3b6fa0b45e92c920062a01287f
```

> La URL de OnlyOffice debe ser accesible **desde el navegador del cliente**, por eso se usa la IP del servidor y no `localhost` ni el nombre del contenedor.

---

## Seguridad (JWT)

Filebrowser y OnlyOffice comparten el mismo secreto JWT para la comunicación segura. El secreto debe coincidir en tres lugares:

| Archivo | Variable |
|---------|----------|
| `compose.yml` (filebrowser) | `FILEBROWSER_ONLYOFFICE_SECRET` |
| `compose.yml` (onlyoffice) | `JWT_SECRET` |
| `config.yaml` | `integrations.office.secret` |

### Generar un nuevo secreto para producción

```bash
openssl rand -hex 32
```

Reemplazar el valor en los tres lugares mencionados.

---

## Acceso

| Servicio | URL |
|----------|-----|
| Filebrowser | `http://192.168.201.250:8200` |
| OnlyOffice | `http://192.168.201.250:8443` |

### Credenciales por defecto

- **Usuario:** `admin`
- **Contraseña:** `admin`

> Cambiar las credenciales inmediatamente después del primer acceso.

---

## Comandos útiles

```bash
# Ver estado de los contenedores
docker compose ps

# Ver logs en tiempo real
docker compose logs -f

# Ver logs de un servicio específico
docker logs filebrowser
docker logs onlyoffice-file

# Reiniciar los servicios
docker compose restart

# Detener los servicios
docker compose down

# Detener y eliminar volúmenes (BORRA DATOS)
docker compose down -v

# Actualizar imágenes
docker compose pull && docker compose up -d
```

---

## Solución de problemas

### Filebrowser no arranca (Restarting en bucle)

**Causa:** El archivo `config.yaml` no está montado en la ruta correcta.

**Verificar:**
```bash
docker logs filebrowser
```

Si aparece `config file /home/filebrowser/data/config.yaml does not exist`, revisar que el volumen en `compose.yml` apunte a:

```yaml
- ./config.yaml:/home/filebrowser/data/config.yaml
```

Y **NO** a `/home/filebrowser/config.yaml` (sin `data/`).

### OnlyOffice tarda mucho en iniciar

Es normal que OnlyOffice tarde entre 1 y 3 minutos en estar disponible tras el arranque. El healthcheck del compose se encarga de esperar. Verificar con:

```bash
docker inspect --format='{{.State.Health.Status}}' onlyoffice-file
```

### Los documentos no se abren con OnlyOffice

**Verificar que:**
1. OnlyOffice responde en `http://IP_SERVIDOR:8443/welcome/`
2. El JWT secret es idéntico en los tres puntos de configuración
3. La URL en `config.yaml` usa la **IP del servidor** (no localhost)

### Puerto ya en uso

Si al arrancar aparece un error de puerto ocupado:

```bash
# Identificar qué servicio usa el puerto
sudo ss -tlnp | grep :8200
sudo ss -tlnp | grep :8443
```

Cambiar los puertos en `compose.yml` y actualizar la URL en `config.yaml` si se cambia el puerto de OnlyOffice.

---

## Notas

- Pensado para entornos **LAN o laboratorio**
- Compatible con reverse proxy (Nginx, Traefik, Caddy)
- La carpeta `documents/` es compartida entre ambos servicios
- OnlyOffice Community Edition tiene límite de 20 conexiones simultáneas
- La zona horaria está configurada como `America/Lima`
