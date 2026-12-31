<!--
UHM documentation
FILE: README.md
-->
# UniFi Host Manager (UHM)

[![status-maintained](https://img.shields.io/badge/status-maintained-purple.svg)](https://github.com/maravento/uhm)
[![last commit](https://img.shields.io/github/last-commit/maravento/uhm)](https://github.com/maravento/uhm)
[![Stargazers](https://img.shields.io/github/stars/maravento/uhm?label=Stargazers)](https://github.com/maravento/uhm/stargazers)
[![Twitter Follow](https://img.shields.io/twitter/follow/maraventostudio.svg)](https://twitter.com/maraventostudio)

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <p>Many businesses deploy UniFi equipment for their LANs, but its dedicated gateways are costly and do not always provide the required filtering. In addition, their expansion options depend exclusively on the functions available in the device firmware.</p>
      <p><strong>UHM</strong> uses UniFi’s <strong>Third-Party Gateway</strong> mode to move network access control to a Linux server. This preserves the existing wireless and switching infrastructure while centralizing DHCP address assignment, static MAC/IP mapping, access control lists (ACLs), filtering with <code>iptables/ipset</code> and client management on a local network through a web interface, with captive portal (Hotspot) support.</p>
      <p>By running on Linux, UHM allows network capabilities to be expanded without depending on UniFi firmware and additional services to be integrated according to each environment’s needs, such as Squid, Suricata or Samba.</p>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <p>Muchas empresas despliegan equipos UniFi para su red LAN, pero sus gateways dedicados resultan costosos y no siempre ofrecen el filtrado requerido. Además, sus posibilidades de ampliación dependen exclusivamente de las funciones disponibles en el firmware del equipo.</p>
      <p><strong>UHM</strong> aprovecha el modo <strong>Third-Party Gateway</strong> de UniFi para trasladar el control de acceso de la red a un servidor Linux. De este modo, permite conservar la infraestructura inalámbrica y de conmutación existente y centralizar desde una interfaz web la asignación de direcciones DHCP, la asociación estática MAC/IP, las listas de control de acceso (ACL), el filtrado con <code>iptables/ipset</code> y la gestión de clientes en una red local, con soporte para portal cautivo (Hotspot).</p>
      <p>Al ejecutarse sobre Linux, UHM permite ampliar las capacidades de la red sin depender del firmware de UniFi e integrar servicios adicionales según las necesidades de cada entorno, como Squid, Suricata o Samba.</p>
    </td>
  </tr>
</table>

<!-- markdownlint-disable MD033 -->

## REQUIREMENTS

---

### Compatibility

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Only tested on Ubuntu 24.04/26.04 LTS. Other versions or distributions are not tested and are used at your own risk.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Solo probado en Ubuntu 24.04/26.04 LTS. Otras versiones o distribuciones no están probadas y se usan bajo tu responsabilidad.
    </td>
  </tr>
</table>

### Network

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <p>Installation and update require the following:</p>
      <ul>
        <li>Two distinct interfaces, WAN and LAN, must have an UP link and configured global IPv4.</li>
        <li>Internet access is required when installing or updating packages and downloading components.</li>
        <li>The selected LAN IPv4 must be static and persistent.</li>
      </ul>
      <p>The operation continues if the applicable requirements above are met; otherwise, it aborts.</p>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <p>La instalación y actualización requieren lo siguiente:</p>
      <ul>
        <li>Se requieren dos interfaces distintas, WAN y LAN, con enlace UP e IPv4 global configurada.</li>
        <li>Se requiere Internet para instalar o actualizar paquetes y descargar componentes.</li>
        <li>La IPv4 LAN seleccionada debe ser estática y persistente.</li>
      </ul>
      <p>La operación continúa si se cumplen los requisitos anteriores que correspondan; de lo contrario, aborta.</p>
    </td>
  </tr>
</table>

### Hardware

| Resource | Minimum |
|----------|---------|
| CPU | 2 cores |
| RAM | 4 GB |
| Disk | 8 GB |

> These are approximate values. UniFi Network self-hosted accounts for most of the resource use, which varies by version, number of managed devices, and environment. UHM itself (`uhmd.sh`, `uhmleases.sh`, and `pydhcpd.py`) adds little overhead.
>
> Son valores aproximados: UniFi Network self-hosted determina la mayor parte del consumo, que puede variar según la versión, la cantidad de dispositivos y el entorno. UHM (`uhmd.sh`, `uhmleases.sh` y `pydhcpd.py`) añade una carga mínima.

### Software

| Component | Version / Requirement |
|-----------|-----------------|
| UniFi OS Server | 5x or later (when using UniFi OS) |
| UniFi Network (self-hosted or inside UniFi OS) | 10x or later |
| `iptables` | 1.8.10 |
| `ipset` | 7.19 |
| `pydhcpd` | latest |

| Feature | Description | Descripción |
|---|---|---|
| Version checks | `uhmsetup.sh` requires UniFi Network 10x or later in both deployments. For UniFi OS deployments, it also requires UniFi OS 5x or later. Later major versions are accepted for both products. Installation stops if a required version is older or cannot be detected. Successful checks produce no log messages. | `uhmsetup.sh` exige UniFi Network 10x o superior en ambas instalaciones. Cuando utiliza UniFi OS, también exige UniFi OS 5x o superior. Acepta versiones mayores futuras de ambos productos. La instalación se detiene si una versión requerida es inferior o no puede detectarse. Las comprobaciones satisfactorias no generan mensajes de log. |
| UniFi installation | `UHM` checks whether UniFi Network self-hosted or UniFi OS Server is installed. If neither is found, `uhmsetup.sh` offers to install one by downloading and running [`unifisetup.sh`](https://raw.githubusercontent.com/maravento/vault/refs/heads/master/scripts/bash/unifisetup.sh) with the option chosen. | `UHM` comprueba si UniFi Network self-hosted o UniFi OS Server está instalado. Si no encuentra ninguno, `uhmsetup.sh` ofrece instalarlo descargando y ejecutando [`unifisetup.sh`](https://raw.githubusercontent.com/maravento/vault/refs/heads/master/scripts/bash/unifisetup.sh) con la opción elegida. |

### Instance

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <p>Each UHM installation manages one UniFi Network in <strong>Third-Party Gateway</strong> mode and one IPv4 subnet, which can be shared by multiple ESSIDs with or without a captive portal. Client authorization uses MAC/IP lists or vouchers.</p>
      <p>For example, the same Network and subnet can serve a guest ESSID with vouchers and a corporate ESSID without a captive portal. Corporate devices must be authorized in the MAC/IP lists. With Hotspot enabled, unknown clients enter the grace period regardless of their ESSID.</p>
      <p>UHM does not simultaneously manage multiple VLANs with different subnets. Other Networks on the controller require their own DHCP, routing and firewall services.</p>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <p>Cada instalación de UHM administra una Network de UniFi en modo <strong>Third-Party Gateway</strong> y una única subred IPv4, que puede ser compartida por varios ESSID, con o sin portal cautivo. La autorización se aplica por cliente mediante listas MAC/IP o vouchers.</p>
      <p>Por ejemplo, la misma Network y subred pueden servir a un ESSID de invitados con vouchers y a otro corporativo sin portal cautivo. Los dispositivos corporativos deben estar autorizados en las listas MAC/IP. Con Hotspot habilitado, los clientes desconocidos entran en el periodo de gracia independientemente del ESSID.</p>
      <p>UHM no administra simultáneamente varias VLAN con subredes diferentes. Las otras Networks del controlador requieren sus propios servicios de DHCP, enrutamiento y firewall.</p>
    </td>
  </tr>
</table>

### Network Topology and Services

```text
UniFi Controller
│
├── Managed Network
│   Third-Party Gateway · One private IPv4 subnet
│   │
│   └── UHM
│       ├── DHCP (PyDHCP)
│       ├── DNS (Unbound, integrated with PyDHCP)
│       ├── Firewall (iptables/ipset)
│       ├── Client access management
│       └── Optional services:
│           ├── Suricata (network monitoring)
│           ├── Squid (web proxy)
│           └── Samba (file sharing)
│
└── Other Networks (separate VLANs, SSIDs, etc.)
    └── Independent DHCP, routing and firewall
```

### Mandatory

| Component | Used by | Purpose | Propósito |
|-----------|---------|---------|-----------|
| **UniFi Network (self-hosted)** | `uhmd`, `uhmhotspot.sh` | The managed Network must use **Third-Party Gateway** mode. The captive portal and vouchers apply when Hotspot is enabled. Local admin account. See Instance above for the single-Network limitation. If not detected, `uhmsetup.sh` offers to install it by downloading and running `unifisetup.sh` with the option chosen (UniFi Network or UniFi OS Server). Both installers only consider NICs with an IPv4 address assigned | La Network administrada debe usar el modo **Third-Party Gateway**. El portal cautivo y los vouchers aplican cuando se habilita Hotspot. Cuenta de admin local. Ver Instance arriba para la limitación de Network única. Si no se detecta, `uhmsetup.sh` ofrece instalarlo descargando y ejecutando `unifisetup.sh` con la opción elegida (UniFi Network o UniFi OS Server). Ambos instaladores solo consideran NIC con IPv4 asignada |
| **pydhcp** | `uhmd` (verified at startup) | `uhmsetup.sh` clones `pydhcp` and runs its interactive installer, `pysetup.sh`, which asks for the network settings and saves them to `pydhcp.env`. If PyDHCP is already installed, `uhmsetup.sh` asks before running `pysetup.sh --update`. Only one DHCP server may be active | `uhmsetup.sh` clona `pydhcp` y ejecuta su instalador interactivo, `pysetup.sh`, que solicita la configuración de red y la guarda en `pydhcp.env`. Si PyDHCP ya está instalado, `uhmsetup.sh` pregunta antes de ejecutar `pysetup.sh --update`. Solo debe haber un servidor DHCP activo |
| **Unbound** | `uhmleases.sh`, PyDHCP | Required DNS resolver installed and configured exclusively by PyDHCP, which publishes DHCP lease and reservation names. | Resolver DNS obligatorio instalado y configurado exclusivamente por PyDHCP, que publica los nombres de concesiones y reservas DHCP. |
| **apache2** | panel | Installed by `uhmsetup.sh` together with `apache2-bin`, `apache2-data`, `apache2-doc`, `apache2-utils` and `libapache2-mod-php`; `apache2-doc` is then reinstalled. The web panel is installed automatically and uses port 4048 | Lo instala `uhmsetup.sh` junto con `apache2-bin`, `apache2-data`, `apache2-doc`, `apache2-utils` y `libapache2-mod-php`; después reinstala `apache2-doc`. El panel web se instala automáticamente y utiliza el puerto 4048 |
| **git** | `uhmsetup.sh` (install time only) | Clones the pydhcp repository | Clona el repositorio de pydhcp |
| **iptables** + **ipset** | `uhmiptables.sh` | `uhmsetup.sh` installs the full firewall in `/etc/uhm/fw`. Optional blocks are turned on or off from the FWView tab | `uhmsetup.sh` instala el firewall completo en `/etc/uhm/fw`. Los bloques opcionales se activan o desactivan desde la pestaña FWView |
| **bash**, **curl**, **jq** | `uhmd`, `uhmhotspot.sh`, `uhmleases.sh` | Script execution, UniFi API access, JSON reading | Ejecución de scripts, acceso a la API de UniFi y lectura de datos JSON |
| **openssl** | `uhmsetup.sh` (install time only) | Computes `UNIFI_CERT_PIN` from the controller's TLS certificate | Calcula `UNIFI_CERT_PIN` a partir del certificado TLS del controlador |
| **python3** | `uhmleases.sh` (runtime), `uhmsetup.sh` (install time) | Applies ownership and permissions to opened DHCP files. The installer uses Python for port checks and update checks | Aplica propietario y permisos a archivos DHCP abiertos. El instalador usa Python para comprobar puertos y realizar comprobaciones de actualización |
| **coreutils**, **grep** | all bash scripts in the project | Text/field parsing (MAC/IP/ACL lines, DHCP config, logs) | Parseo de texto/campos (líneas MAC/IP/ACL, config DHCP, logs) |
| **sed** | `uhmd.sh`, `uhmleases.sh`, `uhmhotspot.sh` | Direct edits to ACL and configuration files | Edición directa de archivos ACL y de configuración |
| **util-linux** (`flock`) | all bash scripts in the project | Prevents overlapping runs of the same script | Evita que se solapen dos ejecuciones del mismo script |
| **iproute2** (`ip`, `ss`) | `uhmsetup.sh` (install time), `uhmiptables.sh`, `uhmd.sh` | `ss` checks whether a port is already in use; `ip link show` verifies that `WAN_IFACE` exists before the NAT rule names it | `ss` comprueba si un puerto ya está en uso; `ip link show` verifica que `WAN_IFACE` exista antes de que la regla NAT la nombre |
| **libc-bin** (`getent`) | `uhmleases.sh` | Checks that the `pydhcpd` user and group exist | Verifica que el usuario y grupo `pydhcpd` existan |
| **findutils** (`find`) | `uhmsetup.sh` | Used for filesystem operations; uninstall removes the complete installation directory. Backups remain in `BACKUP_DIR` | Se utiliza en operaciones de archivos; la desinstalación elimina el directorio completo. Los respaldos permanecen en `BACKUP_DIR` |
| **procps** (`sysctl`) | `uhmiptables.sh` | Enables IPv4 forwarding | Habilita el forwarding IPv4 |
| **systemd** (`systemctl`) | `uhmd`, `uhmreload.sh`, `serviceswatch.sh`, `uhmleases.sh`, `uhmalert.sh`, `uhmtool.sh`, `api.php` | Manages/checks the `uhmd`/`pydhcpd`/UniFi services | Gestiona/verifica los servicios `uhmd`/`pydhcpd`/UniFi |
| **cron** | `serviceswatch.sh` (installed automatically), `uhmbk.sh` | Runs the service supervisor every minute | Ejecuta cada minuto el supervisor de servicios |
| **logrotate** | `uhmsetup.sh` (writes `/etc/logrotate.d/uhm`, and sets `weekly`, `rotate 7` in `/etc/logrotate.d/apache2`) | Rotates `/var/log/uhm.log` weekly; without it the shared log grows without limit | Rota `/var/log/uhm.log` cada semana; sin él el log compartido crece sin límite |
| **zip** | `tools/uhmbk.sh` | Creates a monthly compressed configuration archive under `/etc/bak/uhm` | Crea cada mes un archivo comprimido con la configuración en `/etc/bak/uhm` |
| **unzip** | `tools/uhmbk.sh` | Opens the backup chosen in `--restore` | Abre la copia elegida en `--restore` |

### Optional components

| Component | Requirements | Purpose | Propósito |
|-----------|--------------|---------|-----------|
| **WPAD/PAC** | Existing PAC served by PyDHCP | `uhmleases.sh` probes the PAC and rebuilds its DHCP option 252 advertisement | `uhmleases.sh` consulta el PAC y reconstruye su anuncio mediante la opción DHCP 252 |

```bash
# Supporting packages -- uhmsetup.sh installs missing dependencies
sudo apt update
sudo apt install -y bash curl jq iptables ipset cron python3 python3-yaml openssl coreutils util-linux iproute2 grep sed systemd libc-bin findutils procps logrotate git zip unzip expect gzip diffutils arptables ebtables kmod ulogd2 unbound sudo

# Installed by uhmsetup.sh, not by hand:
#   • pydhcp (DHCP backend) — https://github.com/maravento/pydhcp
#   • apache2, apache2-bin, apache2-data, apache2-doc, apache2-utils,
#     libapache2-mod-php (panel); apache2-doc is then reinstalled
```

| Feature | Description | Descripción |
|---|---|---|
| Squid and WPAD | PyDHCP generates a proxy PAC when a supported Squid package is installed, its service is active, and its port listens on the LAN address or all addresses. `PYDHCP_SQUID_PORT` selects the port when provided. Otherwise, the installer reads the first explicit `http_port`, excluding `intercept` and `tproxy`, with `3128` as fallback. An invalid explicit override aborts when Squid is installed. Without an available proxy, the generated PAC returns `DIRECT`. | PyDHCP genera un PAC con proxy cuando existe un paquete Squid compatible, su servicio está activo y su puerto escucha en la LAN o en todas las direcciones. `PYDHCP_SQUID_PORT` selecciona el puerto cuando está definido. En otro caso, el instalador lee el primer `http_port` explícito, excluyendo `intercept` y `tproxy`, con `3128` como alternativa. Un valor explícito inválido detiene el instalador cuando Squid está instalado. Sin un proxy disponible, el PAC generado devuelve `DIRECT`. |
| Startup requirements | To start, UHM requires an active `pydhcpd`. With Hotspot enabled, it also requires a successful UniFi controller login. If a required service remains unavailable after the startup grace period, `uhmd` exits. If the missing service is UniFi, `uhmd` first removes expired vouchers and, when needed, loads DHCP and the firewall. UHM also needs to find `uhmreload.sh` to start. If `uhmiptables.sh` is missing, the reload aborts before touching the firewall. If the script exists but fails when run, the reload stops and the firewall may be incomplete; the daemon can still run and classify clients. | Para iniciar, UHM requiere que `pydhcpd` esté activo. Con Hotspot habilitado, también requiere iniciar sesión en el controlador UniFi. Si un servicio requerido sigue sin estar disponible al terminar la espera de arranque, `uhmd` termina. Si el servicio que falta es UniFi, `uhmd` antes retira los vouchers vencidos y, cuando hace falta, carga DHCP y el firewall. También necesita encontrar `uhmreload.sh` para arrancar. Si falta `uhmiptables.sh`, la recarga aborta antes de tocar el firewall. Si el script existe pero falla al ejecutarse, la recarga se interrumpe y el firewall puede quedar incompleto; aun así, el daemon puede seguir funcionando y clasificando clientes. |
| Package upgrades | Each script checks its dependencies on every run. While apt upgrades one of them, for example `systemd`, dpkg marks it `unpacked` or `half-configured` for a few seconds. A script that runs in that window logs `ERROR: dependency 'systemd' is not installed -abort` and stops. This is not a fault: the next run passes once the upgrade ends. Confirm it by matching the time of the message with `/var/log/dpkg.log`. | Cada script comprueba sus dependencias en cada ejecución. Mientras apt actualiza una de ellas, por ejemplo `systemd`, dpkg la marca `unpacked` o `half-configured` durante unos segundos. Un script que se ejecute en ese intervalo registra `ERROR: dependency 'systemd' is not installed -abort` y se detiene. No es una falla: la siguiente ejecución pasa cuando termina la actualización. Para confirmarlo, compare la hora del mensaje con `/var/log/dpkg.log`. |

## REPOSITORY STRUCTURE

---

```
uhm/                                # deployed to: /etc/uhm [0700 root:root]
├── uhm.env                         # generated configuration [0600 root:root]
├── acl/                            # UHM data files [0700 root:root]
│   ├── uhm-auth.txt                # clients authorized by voucher [0600 root:root]
│   ├── uhm-grace.txt               # clients in the grace period [0600 root:root]
│   └── uhm-queue.txt               # MACs queued for lease removal [0600 root:root]
│
├── config/                         # service, web and firewall templates
│   ├── fw/                         # deployed to: /etc/uhm/fw [0700 root:root]
│   │   ├── uhmiptables.sh          # firewall ruleset [0750 root:root]
│   │   └── toggles.conf            # firewall switches [0600 root:root]
│   ├── service/                    # systemd configuration
│   │   └── uhmd.service            # deployed to: /etc/systemd/system/uhmd.service [0644 root:root]
│   └── web/                        # Apache2 and sudo configuration
│       ├── uhmweb.conf             # deployed to: /etc/apache2/sites-available/uhmweb.conf [0644 root:root]
│       └── uhmweb.sudoers          # deployed to: /etc/sudoers.d/uhmweb [0440 root:root]
│
├── core/                           # daemon and core scripts [0700 root:root]
│   ├── uhmd.sh                     # client classification and reloads [0750 root:root]
│   ├── uhmleases.sh                # reconciles DHCP leases and ACLs [0750 root:root]
│   └── uhmreload.sh                # applies DHCP and firewall changes [0750 root:root]
│
├── tools/                          # utilities [0700 root:root]
│   ├── uhmenv.sh                   # shared Bash configuration reader [0644 root:root]
│   ├── uhmalert.sh                 # sends log alerts via ntfy.sh [0750 root:root]
│   ├── uhmbk.sh                    # backs up and restores UHM configuration [0750 root:root]
│   ├── uhmtool.sh                  # JSON backend for the web panel [0750 root:root]
│   └── uhmhotspot.sh               # Hotspot-only client and voucher tool [0750 root:root]
│
├── web/                            # deployed to: /var/www/uhm [0755 root:root]
│   ├── aclview/                    # ACL editor directory [0755 root:root]
│   │   └── index.php               # ACL editor [0644 root:root]
│   ├── logview/                    # log viewer directory [0755 root:root]
│   │   └── index.php               # daemon log viewer [0644 root:root]
│   ├── toolview/                   # reports directory [0755 root:root]
│   │   └── index.php               # ACL and UniFi reports [0644 root:root]
│   ├── fwview/                     # firewall switches directory [0755 root:root]
│   │   └── index.php               # firewall switches [0644 root:root]
│   ├── api.php                     # reads uhm.log; calls uhmtool.sh through sudo [0644 root:root]
│   └── index.html                  # panel entry point [0644 root:root]
│
└── uhmsetup.sh                     # interactive installer, updater and uninstaller
```

### Additional Installed Paths

```text
etc/
├── apache2/
│   └── sites-enabled/
│       └── uhmweb.conf             # link to ../sites-available/uhmweb.conf [0777 root:root]
├── bak/
│   └── uhm                         # configuration backups [0700 root:root]
├── cron.d/
│   ├── serviceswatch               # shared watchdog task [0644 root:root]
│   ├── uhm                         # UHM scheduled tasks [0644 root:root]
│   └── uhm.lock                    # cron writer lock [0600 root:root]
├── logrotate.d/
│   ├── serviceswatch               # shared watchdog log rotation [0644 root:root]
│   └── uhm                         # UHM log rotation policy [0644 root:root]
└── scr/
    └── serviceswatch.sh            # shared services watchdog, downloaded from vault [0750 root:root]

var/
└── log/
    ├── serviceswatch.log           # shared watchdog log [0640 root:adm after rotation]
    ├── uhm.log                     # UHM log [0640 root:www-data]
    └── uhmhotspot.log              # uhmhotspot.sh session log, created on first use [0640 root:adm]
```

## HOW TO USE

---

```bash
git clone --depth=1 https://github.com/maravento/uhm.git
cd uhm

# Install
sudo bash uhmsetup.sh --install

# Update
sudo bash uhmsetup.sh --update

# Uninstall
sudo bash uhmsetup.sh --uninstall

# Status
sudo bash uhmsetup.sh --status

# Interactive menu
sudo bash uhmsetup.sh

# Help
sudo bash uhmsetup.sh --help   # or -h
```

| Action | Description | Descripción |
|---|---|---|
| `sudo bash uhmsetup.sh` | Opens the interactive menu | Abre el menú interactivo |
| `sudo bash uhmsetup.sh --install` | Installs uhm. Aborts if already installed | Instala uhm. Aborta si ya está instalado |
| `sudo bash uhmsetup.sh --update` | Updates the scripts and preserves the configuration, the ACL lists and the firewall. If the web panel is installed, it also renews its sudo rule and installs missing Apache and PHP packages | Actualiza los scripts y conserva la configuración, las listas ACL y el firewall. Si el panel web está instalado, también renueva su regla de sudo e instala los paquetes de Apache y PHP que falten |
| `sudo bash uhmsetup.sh --uninstall` | Uninstalls uhm, with two confirmations up front | Desinstala uhm, con dos confirmaciones al inicio |
| `sudo bash uhmsetup.sh --status` | Reports the services, the panel port, the configuration file and the last log lines. Modifies nothing except resetting the installer log at startup | Informa los servicios, el puerto del panel, el archivo de configuración y las últimas líneas del log. No modifica nada, salvo vaciar el log del instalador al comenzar |
| `sudo bash uhmsetup.sh --help` | Shows the usage | Muestra el uso |

> `uhmsetup.sh` takes one action per run. Without arguments it opens the interactive menu, with the same four actions and an exit option.
>
> `uhmsetup.sh` ejecuta una acción por vez. Sin argumentos abre el menú interactivo, con las mismas cuatro acciones y una opción de salida.

## SCOPE

---

| SCOPE | ALCANCE |
|---|---|
| <ul><li>IPv4 client access management on one UniFi Network site through a local controller account, with PyDHCP as the DHCP backend.</li><li>Manual authorization through MAC/IP lists, with or without Hotspot. With Hotspot enabled, synchronization of voucher sessions and grace, authorization and blocking states for clients on the managed LAN.</li><li>Detection of new clients from DHCP leases and reconciliation of reservations, admission lists and lease removals when authorization changes or grace periods expire.</li><li>Captive-portal authorization of active managed MACs, separately from voucher sessions.</li><li>Deployment and execution of iptables/ipset firewall rules through the configured reload scripts. Reloads run at daemon startup, after relevant list changes and periodically.</li><li>Synchronization of PyDHCP configuration and local DNS publication through PyDHCP’s Unbound integration. Advertisement of the existing PAC when enabled and reachable.</li><li>A web panel installed automatically for client management, service supervision, log consultation and configuration backups.</li></ul> | <ul><li>Gestión del acceso de clientes IPv4 en un sitio de UniFi Network mediante una cuenta local del controlador, con PyDHCP como servidor DHCP.</li><li>Autorización manual mediante listas MAC/IP, con o sin Hotspot. Con Hotspot habilitado, sincronización de sesiones de vouchers y estados de gracia, autorización y bloqueo para los clientes de la LAN administrada.</li><li>Detección de clientes nuevos desde las concesiones DHCP y conciliación de reservas, listas de admisión y eliminación de concesiones cuando cambia la autorización o vencen los periodos de gracia.</li><li>Autorización en el portal cautivo de las MAC gestionadas activas, separada de las sesiones de vouchers.</li><li>Despliegue y ejecución de reglas de firewall iptables/ipset mediante los scripts de recarga configurados. Las recargas se ejecutan al arrancar el demonio, ante cambios relevantes en las listas y periódicamente.</li><li>Sincronización de la configuración de PyDHCP y de la publicación DNS local mediante su integración con Unbound. Anuncio del PAC existente cuando está habilitado y responde.</li><li>Un panel web instalado automáticamente para gestionar clientes, supervisión de servicios, consulta de registros y respaldos de configuración.</li></ul> |
| **OUT OF SCOPE** | **FUERA DE ALCANCE** |
| <ul><li>DHCP backends other than PyDHCP and IPv6 access management.</li><li>Installer configuration for remote controllers or multiple controllers or UniFi sites. Installation detects a single controller on the same server.</li><li>Captive-portal authorization of wired clients or an entire VLAN. Wired clients use manual authorization lists.</li><li>UniFi Teleport integration and installation of complementary proxy, intrusion-detection or file-sharing services.</li><li>Independent DNS or PAC deployment: Unbound and WPAD/PAC are deployed by PyDHCP. UHM configuration backups do not replace PyDHCP backups.</li></ul> | <ul><li>Servidores DHCP distintos de PyDHCP y gestión del acceso mediante IPv6.</li><li>Configuración mediante el instalador de controladores remotos, varios controladores o varios sitios UniFi. La instalación detecta un único controlador en el mismo servidor.</li><li>Autorización mediante portal cautivo de clientes cableados o de una VLAN completa. Los clientes cableados utilizan listas de autorización manual.</li><li>Integración con UniFi Teleport e instalación de servicios complementarios de proxy, detección de intrusiones o archivos compartidos.</li><li>Despliegue independiente de DNS o PAC: Unbound y WPAD/PAC se despliegan mediante PyDHCP. Los respaldos de configuración de UHM no sustituyen los de PyDHCP.</li></ul> |

## UNIFI HARDWARE VS UHM

---

**UniFi gateway alone:**

| Stage | Description | Descripción |
|---|---|---|
| **Joins the SSID** | DHCP lease from the gateway | Concesión DHCP del gateway |
| **Before redeeming a voucher** | Held at the captive portal by the AP. Tracked only as an unauthorized guest session | Retenido en el portal cautivo por el AP. Solo se rastrea como sesión de invitado no autorizada |
| **Redeems a valid voucher** | Marked authorized; keeps whatever IP it already had | Queda autorizado; conserva la IP que ya tenía |
| **While authorized** | Full access until the voucher expires | Acceso completo hasta que expire el voucher |
| **Voucher expires** | Back to the captive portal; must redeem another one | Vuelve al portal cautivo; debe canjear otro |
| **Never redeems a voucher** | Remains at the portal and keeps a DHCP lease while retrying | Permanece en el portal y conserva una concesión DHCP mientras vuelve a intentarlo |
| **Admin unauthorizes / deletes the voucher** | Client returns to the portal | El cliente vuelve al portal |
| **Corporate / infrastructure devices** | Need a separate SSID, VLAN or manual per-client authorization | Requieren un SSID aparte, una VLAN o autorización manual por cliente |
| **Durable record of voucher activity** | `stat/voucher` drops a voucher once it expires or its quota runs out | `stat/voucher` descarta un voucher cuando expira o se agota su cuota |
| **Hardware required** | UDM, UDM-Pro, Cloud Key or equivalent gateway | UDM, UDM-Pro, Cloud Key o gateway equivalente |

**UniFi Host Manager (UHM):**

| Stage | Description | Descripción |
|---|---|---|
| **Joins the SSID** | DHCP lease from `pydhcpd`, assigned from the block pool range (`SERV_INI_RANGE_BLOCK`-`SERV_END_RANGE_BLOCK`) | Concesión DHCP de `pydhcpd`, asignada desde el rango de bloqueo (`SERV_INI_RANGE_BLOCK`-`SERV_END_RANGE_BLOCK`) |
| **Before redeeming a voucher** | Added to `uhm-grace.txt` with the time of first contact. The `macgrace` ipset limits access to the portal ports. The UniFi AP answers its DNS queries (see *DNS and captive portal probes*) | Se añade a `uhm-grace.txt` con la hora del primer contacto. El ipset `macgrace` limita el acceso a los puertos del portal. El AP de UniFi responde sus consultas DNS (ver *DNS and captive portal probes*) |
| **Redeems a valid voucher** | Added to `uhm-auth.txt`, assigned a **fixed IP** in the hotspot range, DHCP lease released, and disconnected so it reconnects with the new IP | Se añade a `uhm-auth.txt`, recibe una **IP fija** del rango del hotspot, se libera su concesión DHCP y se desconecta al cliente para que vuelva a conectarse con la IP nueva |
| **While authorized** | Same, plus firewall enforcement via the `machotspot` ipset and optional Squid/proxy routing | Igual, más la aplicación de firewall vía el ipset `machotspot` y el enrutamiento opcional por Squid/proxy |
| **Voucher expires** | Removed from `uhm-auth.txt`, lease released, re-enters `uhm-grace.txt` with a **fresh** grace timer — same as a brand-new client | Se elimina de `uhm-auth.txt`, se libera su lease y vuelve a entrar a `uhm-grace.txt` con un temporizador de gracia **nuevo** — igual que un cliente recién llegado |
| **Never redeems a voucher** | After `BLOCKDHCP_GRACE_SECONDS` (default 24h) it moves permanently to `blockdhcp.txt` and `pydhcpd` **stops assigning it an IP address** | Tras `BLOCKDHCP_GRACE_SECONDS` (default 24h) pasa permanentemente a `blockdhcp.txt` y `pydhcpd` **deja de asignarle una dirección IP** |
| **Admin unauthorizes / deletes the voucher** | Removed from `uhm-auth.txt` and sent back through the grace cycle. The stale UniFi session it leaves behind cannot re-authorize it — only a new voucher can | Se elimina de `uhm-auth.txt` y vuelve al ciclo de gracia. La sesión residual que UniFi deja atrás no puede reautorizarlo: solo un voucher nuevo puede |
| **Corporate / infrastructure devices** | Listed in `mac-*.txt`: fixed address and no timer at the DHCP level, plus automatic `authorize-guest` in UniFi every cycle so the AP never holds them at the portal on a Guest/Hotspot LAN | Se listan en `mac-*.txt`: dirección fija y sin temporizador a nivel DHCP, más `authorize-guest` automático en UniFi cada ciclo para que el AP nunca los retenga en el portal en una WLAN Guest/Hotspot |
| **Durable record of voucher activity** | `/var/log/uhm.log` records voucher activity. The installer configures weekly rotation with 7 retained archives during installation and update. `uhmhotspot.sh` queries the live controller; it does not read this log | `/var/log/uhm.log` registra la actividad de vouchers. El instalador configura rotación semanal con 7 archivos conservados durante la instalación y la actualización. `uhmhotspot.sh` consulta el controlador en vivo; no lee este log |
| **Hardware required** | One UniFi AP plus a Linux host running the self-hosted controller | Un AP UniFi más un host Linux corriendo el controlador self-hosted |

## UNIFI PRE-CONFIGURATION

---

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      For deployments using Hotspot, configure the UniFi Network controller before starting <code>uhmd</code>: <ol> <li><strong>Guest SSID</strong>: enable Hotspot / Captive Portal if using voucher authentication.</li> <li><strong>SSID name and admin password</strong>: both must already exist in UniFi; <code>UHM</code> neither creates nor modifies them and only obtains them through the controller API. There is not enough information on this subject to establish UniFi's password policy with any certainty, so what follows is set by <code>UHM</code> itself for <code>UNIFI_PASSWORD</code> and for the SSID, independently of what the controller accepts or rejects. The only limit that is UniFi's own is the SSID length (1-32 bytes, 31 on some versions). This is what <code>UHM</code> can handle when it receives them through the API: <ul> <li><strong>Key path:</strong> <code>/etc/uhm/uhm.env</code></li> <li><strong>Format:</strong> <code>KEY=value</code> lines with no quoting. Letters, digits, accents, spaces between words (<code>GUEST WIFI</code>) and any punctuation are accepted, including <code>=</code>, <code>#</code>, <code>$</code>, <code>\</code> and quotes inside the text.</li> <li><strong><code>uhm.env</code> condition:</strong> the first and the last character of the value must be visible and other than a quote. A leading or trailing space, or a value wrapped in quotes, therefore makes the line malformed and every <code>UHM</code> script aborts on reading it. <code>uhmsetup.sh</code> rejects such a password at the prompt, so the condition is caught during install and not on the first daemon start.</li> </ul> </li> <li><strong>Landing Page</strong>: after authorization the client moves from the <code>uhm-grace.txt</code> range to the <code>uhm-auth.txt</code> range and receives a new lease. What the browser shows during that change depends on the option chosen in <em>Success Landing Page</em>: <ul> <li><em>Success Message</em>: the browser temporarily shows HTTP 404 until the change completes.</li> <li><em>Custom URL</em>, with a local or external URL such as <code>https://www.google.com</code>: the browser keeps trying until it opens that URL, without HTTP 404.</li> </ul> Do <strong>not</strong> enable <em>HTTPS Redirection Support</em>, <em>Encrypted URL</em>, <em>Secure Portal</em>, or <em>Domain</em> — the portal must be served over plain HTTP (e.g. <code>http://&lt;controller-ip&gt;:8880/guest/s/default/</code>).</li> <li>Do <strong>not</strong> use <em>Pre-Authorization Allowances</em> or <em>Post-Authorization Restrictions</em> — they interfere with iptables' redirect of the client's authentication flow.</li> <li><strong>Administrator's choice</strong>: <em>Client Device Isolation</em> blocks all device-to-device traffic on the SSID. That also blocks every discovery protocol clients use to find network printers and scanners, such as mDNS/Bonjour, WSD and SSDP. <br> Unicast to the device's IP keeps working. The symptom is therefore a printer that the "Add printer" wizard does not find, but that prints correctly when its IP is entered by hand. <br> Decide according to what the SSID must support: <ul> <li>Keep it enabled when clients only need internet access, with no Samba shares and no network printers. It is the safer default for a pure guest network.</li> <li>Disable it when clients must reach Samba shares or network printers, since otherwise they cannot see each other.</li> </ul> This setting is independent of the captive portal. The portal page isolates nothing; the isolation comes from this setting.</li> <li><strong>Optional, best practice</strong>: configure <em>UAPSD</em> according to the network's needs. <ul> <li>Advantages: reduces battery consumption on compatible Wi-Fi clients via WMM Power Save.</li> <li>Disadvantages: some clients may experience delays or issues with multicast/broadcast traffic during power-save mode, affecting discovery services like mDNS and SSDP.</li> </ul> Does not affect <code>UHM</code>'s MAC-based tracking. </li> <li><strong>Optional, best practice</strong>: enable <em>Proxy ARP</em> — improves wireless efficiency (the AP answers ARP/NDP requests on behalf of known clients instead of broadcasting them over the air). Does not affect <code>UHM</code>'s MAC-based tracking.</li> <li>Do <strong>not</strong> enable 2FA on the account — otherwise <code>uhmd</code> cannot authenticate against the UniFi API.</li> <li><strong>Site</strong>: the installer lists the controller's sites and writes the selected site's internal name to <code>UNIFI_SITE</code>. With one site it selects it automatically. With several it shows a numbered menu; Enter selects <code>default</code>.</li> <li><strong>If the controller host has two NICs</strong> (WAN + LAN), set <code>system_ip</code> in <code>/var/lib/unifi/system.properties</code> to the LAN IP and restart UniFi.</li> <li><strong>Wi-Fi 7 APs</strong>: disable <em>MLO (Multi-Link Operation)</em> on the guest SSID. <br> IEEE 802.11be defines a Multi-Link Device (MLD) address separate from the MAC address of each physical link. <code>UHM</code> tracks and authorizes clients strictly by MAC, through DHCP static reservations, the UniFi API and iptables/ipset, so an MLO client could be seen inconsistently across those layers. <br> This is a characteristic of the Wi-Fi 7 standard, not a UniFi bug.</li> <li><strong>If you use Squid Proxy with Proxymon</strong>: there is no need to configure bandwidth or data limits on the vouchers issued by UniFi. Squid and <code>bandata</code> do that job more efficiently and with finer granularity. For more information visit <a href="https://github.com/maravento/proxymon#bandata">Proxymon: Bandata</a>.</li> </ol>
    </td>
    <td style="width: 50%; vertical-align: top;">
      Si usa Hotspot, configure el controlador UniFi Network antes de iniciar <code>uhmd</code>: <ol> <li><strong>SSID de invitados</strong>: habilitar Hotspot / Portal Cautivo si se usará autenticación por voucher.</li> <li><strong>Nombre del SSID y contraseña del admin</strong>: ambos deben existir previamente en UniFi; <code>UHM</code> no los crea ni los modifica y solo los obtiene mediante la API del controlador. No hay información suficiente sobre este tema que permita establecer con claridad la política de contraseñas de UniFi, así que lo que sigue lo establece <code>UHM</code> para <code>UNIFI_PASSWORD</code> y para el SSID, con independencia de lo que el controlador acepte o rechace. El único límite propio de UniFi es la longitud del SSID (1-32 bytes, 31 en algunas versiones). Esto es lo que puede manejar <code>UHM</code> al recibirlos mediante la API: <ul> <li><strong>Path de claves:</strong> <code>/etc/uhm/uhm.env</code></li> <li><strong>Formato:</strong> líneas <code>CLAVE=valor</code> sin comillas. Se admiten letras, dígitos, tildes, espacios entre palabras (<code>GUEST WIFI</code>) y cualquier signo de puntuación, incluidos <code>=</code>, <code>#</code>, <code>$</code>, <code>\</code> y comillas dentro del texto.</li> <li><strong>Condición de <code>uhm.env</code>:</strong> el primer y el último carácter del valor deben ser visibles y distintos de una comilla. Por tanto, un espacio al inicio o al final, o un valor envuelto en comillas, deja la línea mal formada y provoca que los scripts de <code>UHM</code> aborten al leerla. <code>uhmsetup.sh</code> rechaza esa contraseña en el prompt, así que la condición se detecta durante la instalación y no en el primer arranque del demonio.</li> </ul> </li> <li><strong>Landing Page</strong>: tras la autorización, el cliente pasa del rango de <code>uhm-grace.txt</code> al de <code>uhm-auth.txt</code> y recibe una nueva concesión. Lo que muestra el navegador durante ese cambio depende de la opción elegida en <em>Success Landing Page</em>: <ul> <li><em>Success Message</em>: el navegador muestra temporalmente HTTP 404 hasta que el cambio se completa.</li> <li><em>Custom URL</em>, con una URL local o externa como <code>https://www.google.com</code>: el navegador sigue intentándolo hasta abrir esa URL, sin HTTP 404.</li> </ul> <strong>No</strong> habilitar <em>HTTPS Redirection Support</em>, <em>Encrypted URL</em>, <em>Secure Portal</em> ni <em>Domain</em> — el portal debe servirse por HTTP plano (ej. <code>http://&lt;controller-ip&gt;:8880/guest/s/default/</code>).</li> <li><strong>No</strong> usar <em>Pre-Authorization Allowances</em> ni <em>Post-Authorization Restrictions</em> — interfieren con la redirección de iptables del flujo de autenticación del cliente.</li> <li><strong>Decisión del administrador</strong>: <em>Client Device Isolation</em> bloquea todo el tráfico entre equipos del SSID. Con ello bloquea también todos los protocolos de descubrimiento que los clientes usan para encontrar impresoras y escáneres de red, como mDNS/Bonjour, WSD y SSDP. <br> El unicast a la IP del equipo sigue funcionando. Por eso el síntoma es una impresora que el asistente de "Agregar impresora" no encuentra, pero que imprime correctamente al introducir su IP a mano. <br> Decida según lo que el SSID deba soportar: <ul> <li>Manténgalo activo cuando los clientes solo necesiten acceso a internet, sin carpetas Samba ni impresoras de red. Es el valor por defecto más seguro para una red de invitados pura.</li> <li>Desactívelo cuando los clientes deban alcanzar carpetas Samba o impresoras de red, ya que de otro modo no pueden verse entre sí.</li> </ul> Este ajuste es independiente del portal cautivo. La página del portal no aísla nada; el aislamiento viene de este ajuste.</li> <li><strong>Opcional, buena práctica</strong>: configurar <em>UAPSD</em> según las necesidades de la red. <ul> <li>Ventajas: reduce el consumo de batería en clientes Wi-Fi compatibles mediante WMM Power Save.</li> <li>Desventajas: algunos clientes pueden presentar retrasos o problemas con tráfico multicast/broadcast durante el ahorro de energía, afectando servicios de descubrimiento como mDNS y SSDP.</li> </ul> No afecta el rastreo por MAC de <code>UHM</code>. </li> <li><strong>Opcional, buena práctica</strong>: activar <em>Proxy ARP</em> — mejora la eficiencia inalámbrica (el AP responde solicitudes ARP/NDP en nombre de clientes conocidos en vez de difundirlas por el aire). No afecta el rastreo por MAC de <code>UHM</code>.</li> <li><strong>No</strong> activar 2FA en la cuenta — de lo contrario <code>uhmd</code> no podrá autenticarse contra la API de UniFi.</li> <li><strong>Sitio</strong>: el instalador lista los sitios del controlador y escribe en <code>UNIFI_SITE</code> el nombre interno del sitio elegido. Con un sitio lo selecciona automáticamente. Con varios muestra un menú numerado; Enter elige <code>default</code>.</li> <li><strong>Si el host del controlador tiene dos NICs</strong> (WAN + LAN), defina <code>system_ip</code> en <code>/var/lib/unifi/system.properties</code> con la IP LAN y reinicie UniFi.</li> <li><strong>APs Wi-Fi 7</strong>: desactivar <em>MLO (Multi-Link Operation)</em> en el SSID de invitados. <br> El estándar IEEE 802.11be define una dirección Multi-Link Device (MLD) distinta de la MAC de cada enlace físico. <code>UHM</code> rastrea y autoriza clientes estrictamente por MAC, mediante reservas DHCP estáticas, la API de UniFi e iptables/ipset, así que un cliente MLO podría verse de forma inconsistente entre esas capas. <br> Es una característica del estándar Wi-Fi 7, no un bug de UniFi.</li> <li><strong>Si usa Squid Proxy con Proxymon</strong>: no es necesario configurar límites de ancho de banda o de datos en los vouchers expedidos por UniFi. Squid y <code>bandata</code> hacen ese trabajo de forma más eficiente y granular. Para mayor información visite <a href="https://github.com/maravento/proxymon#bandata">Proxymon: Bandata</a>.</li> </ol>
    </td>
  </tr>
</table>

> **⚠️ WARNING -- Captive portal URL:** The portal path is `http://<controller-ip>:8880/guest/s/default/`. Opening `http://<controller-ip>:8880/` without that path returns `HTTP Status 400 – Bad Request` from the UniFi controller.
>
> **⚠️ WARNING -- URL del portal cautivo:** La ruta del portal es `http://<controller-ip>:8880/guest/s/default/`. Abrir `http://<controller-ip>:8880/` sin esa ruta devuelve `HTTP Status 400 – Bad Request` desde el controlador UniFi.

### 2FA and Remote Access

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmremote.png" width="50%"></a>
</p>
<p align="center"><i>Remote Access via unifi.ui.com</i></p>
<p align="center"><i>Acceso remoto vía unifi.ui.com</i></p>

| Feature | Description | Descripción |
|---|---|---|
| Remote Access | UHM can coexist with UniFi Remote Access. Remote Access can be enabled on a locally administered, self-hosted UniFi Network Server managed by UHM. Local access uses Admin and password by default. Access through [unifi.ui.com](https://unifi.ui.com) uses email, password and MFA Login Authentication by default. | UHM puede coexistir con UniFi Remote Access. Remote Access puede habilitarse en un UniFi Network self-hosted con administración local, gestionado por UHM. El acceso local utiliza Admin y contraseña de forma predeterminada. El acceso mediante [unifi.ui.com](https://unifi.ui.com) utiliza correo, contraseña y MFA Login Authentication de forma predeterminada. |
| API account 2FA | Enabling 2FA OTP, generated by an authenticator app, breaks UHM authentication against the UniFi API. | Activar 2FA OTP, generado por una aplicación autenticadora, impide la autenticación de UHM contra la API de UniFi. |
| Multi-Site Management | UHM also coexists with Multi-Site Management enabled on the same console. | UHM también coexiste con Multi-Site Management activado en la misma consola. |

### Required UniFi ports

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">Ports UniFi needs, from the Ubiquiti reference. The firewall does not open each one: access points reach the controller through <code>mac-unlimited</code>, and the captive portal ports open only in Hotspot mode, for clients in grace and authorized hotspot clients.</td>
    <td style="width: 50%; vertical-align: top;">Puertos que necesita UniFi, según la referencia de Ubiquiti. El firewall no abre cada uno: los puntos de acceso llegan al controlador mediante <code>mac-unlimited</code>, y los puertos del portal cautivo se abren solo en modo Hotspot, para los clientes en gracia y los clientes hotspot autorizados.</td>
  </tr>
</table>

| Port | Proto | Direction | Purpose | Propósito |
|---|---|---|---|---|
| 8080 | TCP | LAN → controller | AP-to-controller communication | Comunicación AP-controlador |
| 8880 | TCP | LAN → controller | Captive portal HTTP | Portal cautivo HTTP |
| 8881 | TCP | LAN → controller | Captive portal HTTP alternate | Portal cautivo HTTP alternativo |
| 8882 | TCP | LAN → controller | Captive portal HTTP alternate | Portal cautivo HTTP alternativo |
| 8843 | — | not opened | Captive portal HTTPS -- **not used**: `UHM` only serves the captive portal over plain HTTP, never HTTPS (see UNIFI PRE-CONFIGURATION above) | No usado: `UHM` sirve el portal cautivo solo por HTTP plano, nunca HTTPS (ver UNIFI PRE-CONFIGURATION arriba) |
| 6789 | TCP | LAN → controller | UniFi speed test / throughput measurement | Prueba de velocidad UniFi / medición de throughput |
| 10001 | UDP | LAN ↔ APs | Device discovery | Descubrimiento de dispositivos |
| 3478 | UDP | LAN → WAN | STUN for APs behind NAT | STUN para APs detrás de NAT |
| 123 | UDP | LAN → WAN | NTP time sync | Sincronización NTP |

> For the full list of UniFi required ports see: [help.ui.com/hc/en-us/articles/218506997](https://help.ui.com/hc/en-us/articles/218506997-Required-Ports-Reference)
>
> Para la lista completa de puertos requeridos por UniFi, consulte: [help.ui.com/hc/en-us/articles/218506997](https://help.ui.com/hc/en-us/articles/218506997-Required-Ports-Reference)

## HOW IT WORKS

---

### Mechanism

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      UHM works with or without Hotspot. The two mechanisms, <strong>Hotspot</strong> and <strong>Manual</strong>, define how clients are authorized and blocked. The administrator chooses the path during installation: the installer lists the SSIDs and asks the Hotspot question, and the answer sets <code>UNIFI_HOTSPOT_ENABLED</code> in <code>uhm.env</code>. If there are no SSIDs during installation, it issues a WARNING and continues with <strong>Manual</strong>. The SSID selected during installation validates Hotspot configuration; it does not restrict DHCP classification to that SSID.
    </td>
    <td style="width: 50%; vertical-align: top;">
      UHM puede trabajar con o sin Hotspot. Los dos mecanismos, <strong>Hotspot</strong> y <strong>Manual</strong>, definen cómo se autorizan y bloquean los clientes. El administrador decide el camino durante la instalación: el instalador lista los SSID y lanza la pregunta de Hotspot, cuya respuesta fija <code>UNIFI_HOTSPOT_ENABLED</code> en <code>uhm.env</code>. Si no hay SSID durante la instalación, lanza un AVISO y continúa con <strong>Manual</strong>. El SSID seleccionado durante la instalación permite validar la configuración de Hotspot; no restringe la clasificación DHCP a ese SSID.
    </td>
  </tr>
</table>

#### Installer Validation

| Check | Description | Descripción |
|---|---|---|
| No usable SSID in a valid response | If the request fails or the response is invalid, setup aborts. Otherwise, if no usable SSID remains, setup logs a warning and selects Manual mode automatically. It skips the Hotspot question, voucher IP range and grace period. | Si falla la consulta o la respuesta es inválida, la instalación se detiene. Si la respuesta es válida y no queda ningún SSID utilizable, el instalador registra una advertencia y selecciona el modo Manual automáticamente. Omite la pregunta de Hotspot, el rango de IP para vouchers y el período de gracia. |
| UniFi names | The SSID cannot start or end with a quote or a space; setup aborts and asks you to rename it. The username cannot start or end with a quote; setup asks again. | El SSID no puede empezar ni terminar con comilla o espacio; el instalador aborta y pide renombrarlo. El usuario no puede empezar ni terminar con comilla; el instalador vuelve a preguntar. |
| Selected SSID | An affirmative answer requires exactly one matching SSID from UniFi with `is_guest=true`. | Una respuesta afirmativa exige que UniFi devuelva una coincidencia única para el SSID seleccionado con `is_guest=true`. |
| HTTP portal port | Setup checks for an HTTP response on port `8880`, the destination used by the reference firewall. An immediate redirect to HTTPS fails the check. | El instalador comprueba que responda HTTP en el puerto `8880`, el destino que usa el firewall de referencia. Una redirección inmediata a HTTPS hace fallar la comprobación. |
| Retry limit | A failed check logs a warning and repeats the question. After three unsuccessful answers, setup aborts. Answer `n` to select Manual. To choose another SSID, rerun setup. | Si falla una comprobación, el instalador registra una advertencia y vuelve a preguntar. Tras tres respuestas sin confirmar el modo, aborta. Responda `n` para seleccionar Manual. Para elegir otro SSID, vuelva a ejecutar el instalador. |

#### ToolView Validation

| Operation | Description | Descripción |
|---|---|---|
| Hotspot reports | ToolView shows why a report cannot run, for example when UHM is in Manual mode or the configured SSID cannot be matched for the Unauthorized report. The HTTP portal check runs during setup. | ToolView muestra por qué no se puede ejecutar un informe, por ejemplo, cuando UHM está en modo Manual o el SSID configurado no coincide para el informe Unauthorized. El portal HTTP se comprueba durante la instalación. |
| Local ACL operations | Local ACL operations run without contacting UniFi. | Las operaciones de ACL locales se ejecutan sin consultar UniFi. |

#### Operating Modes

| Mode / Modo | Client flow | Flujo del cliente |
|---|---|---|
| **Hotspot**<br>`UNIFI_HOTSPOT_ENABLED=true` | A new unmanaged MAC enters `uhm-grace.txt`. A voucher redeemed at the captive portal of a WiFi SSID moves it to `uhm-auth.txt`; if grace expires without one, it enters `blockdhcp.txt`. Administrator-managed `mac-*.txt` lists keep their authorization role. It requires the captive portal enabled on the selected SSID, plus the voucher IP range (`UHM_INI_RANGE`, `UHM_END_RANGE`) and the grace duration (`BLOCKDHCP_GRACE_SECONDS`). See «Client Lifecycle and Authentication». | Una MAC nueva sin gestionar entra en `uhm-grace.txt`. Un voucher canjeado en el portal cautivo de un SSID WiFi la pasa a `uhm-auth.txt`; si la gracia vence sin voucher, entra en `blockdhcp.txt`. Las listas `mac-*.txt` del administrador conservan su función de autorización. Requiere el portal cautivo habilitado en el SSID seleccionado, además del rango IP para vouchers (`UHM_INI_RANGE`, `UHM_END_RANGE`) y la duración de la gracia (`BLOCKDHCP_GRACE_SECONDS`). Ver «Client Lifecycle and Authentication». |
| **Manual**<br>`UNIFI_HOTSPOT_ENABLED=false` | Only administrator-managed `mac-*.txt` lists authorize clients. Any other client enters `blockdhcp.txt`. There is no grace period or voucher. Admitting a client is a **manual process by the administrator**: take the MAC out of `blockdhcp.txt` and add it to a `mac-*.txt` list as an active fixed-IPv4 entry. The next reload applies the change and creates its reservation. It needs no portal, and `UHM_INI_RANGE`, `UHM_END_RANGE` and `BLOCKDHCP_GRACE_SECONDS` stay empty. An SSID without a portal can only use this mechanism. | Solo las listas `mac-*.txt` del administrador autorizan clientes. Cualquier otro cliente entra en `blockdhcp.txt`. No hay gracia ni voucher. Admitir a un cliente es un **proceso manual del administrador**: sacar la MAC de `blockdhcp.txt` y añadirla a una lista `mac-*.txt` como entrada activa con IPv4 fija. La siguiente recarga aplica el cambio y crea su reserva. No necesita portal, y `UHM_INI_RANGE`, `UHM_END_RANGE` y `BLOCKDHCP_GRACE_SECONDS` quedan vacías. Un SSID sin portal solo puede usar este mecanismo. |

> **⚠️ WARNING -- Changing mechanisms:** Switching to **Manual** replaces grace and voucher authorization with administrator-managed access. Align any existing UniFi portal configuration with the chosen mechanism and restart `uhmd` so the daemon and subsequent reloads use the same mode.
>
> **⚠️ WARNING -- Cambiar de mecanismo:** Cambiar a **Manual** sustituye la gracia y los vouchers por autorización administrativa. Ajuste cualquier portal UniFi existente al mecanismo elegido y reinicie `uhmd`. El daemon y las recargas posteriores deben utilizar el mismo modo.

#### DNS and captive portal probes

| Client / Cliente | DNS behavior | Comportamiento del DNS |
|---|---|---|
| Guest SSID with captive portal (**Hotspot**) | The UniFi AP redirects TCP and UDP 53 of every client on the guest SSID, authenticated or not, to its own `dnsmasq`. The query never reaches this server, so `uhmiptables.sh` does not see it. The device probe (`msftconnecttest.com`, `connectivitycheck.gstatic.com`, `captive.apple.com` and similar) resolves through the AP; its HTTP request on port 80 is then redirected to the portal | El AP de UniFi desvía el TCP y UDP 53 de todos los clientes del SSID de invitados, autenticados o no, a su propio `dnsmasq`. La consulta nunca llega a este servidor, así que `uhmiptables.sh` no la ve. La sonda del dispositivo (`msftconnecttest.com`, `connectivitycheck.gstatic.com`, `captive.apple.com` y similares) se resuelve a través del AP; su petición HTTP al puerto 80 se redirige después al portal |
| `macgrace` | The firewall grants only the portal ports. Without the AP, its DNS is dropped | El firewall solo concede los puertos del portal. Sin el AP, su DNS se descarta |
| `maclimited`, `machotspot` (`macports`) | Only to `SERVER_IP` (the Unbound of `pydhcp`), TCP and UDP, with a limit of 15 new UDP queries per second per client. DNS to any other server is logged as `DNS-DROP:` and dropped | Solo hacia `SERVER_IP` (el Unbound de `pydhcp`), por TCP y UDP, con un límite de 15 consultas UDP nuevas por segundo y cliente. El DNS hacia cualquier otro servidor se registra como `DNS-DROP:` y se descarta |
| `macunlimited` | Unrestricted | Sin restricción |

```bash
# /tmp/system.cfg on a UniFi AP (excerpt, in order of evaluation)
# every frame entering the guest SSID goes to GUESTIN (default policy DROP)
ebtables -t nat -N GUESTIN -P DROP
ebtables -t nat -A PREROUTING --in-interface wifi0ap0 -j GUESTIN
# DNS (UDP and TCP 53) of every guest goes to GUEST_DNS
ebtables -t nat -N GUEST_DNS -P DROP
ebtables -t nat -A GUESTIN -p 0x800 --ip-proto 17 --ip-dport 53 -j GUEST_DNS
ebtables -t nat -A GUESTIN -p 0x800 --ip-proto 6 --ip-dport 53 -j GUEST_DNS
# authorized guests are checked only after the DNS rules above
ebtables -t nat -A AUTHORIZED_GUESTS --set guest_authorized_mac --set-flags src -j ACCEPT
ebtables -t nat -A GUESTIN -p 0x800 --pkttype-type otherhost -j AUTHORIZED_GUESTS
# HTTP (port 80) of guests not yet authorized is redirected to the portal
ebtables -t nat -A GUESTIN -p 0x800 --ip-proto 6 --ip-dport 80 -j REDIRECT_HTTP
# GUEST_DNS sends the query to the AP itself
ebtables -t nat -N REDIRECT_DNS
ebtables -t nat -A REDIRECT_DNS -j redirect
ebtables -t nat -A GUEST_DNS -p 0x800 --ip-proto 17 --ip-dport 53 -j REDIRECT_DNS
ebtables -t nat -A GUEST_DNS -p 0x800 --ip-proto 6 --ip-dport 53 -j REDIRECT_DNS
# the AP's own dnsmasq answers it
dnsmasq.status=enabled
dnsmasq.1.dev.1.devname=br0
```

> A review of `uhmiptables.sh` alone shows guest DNS as dropped; on a UniFi guest SSID the AP answers it first. To confirm it on an AP, run over SSH, with the device credentials from *Settings → System → Device Authentication*: `grep -E "GUEST_DNS|REDIRECT_DNS|dnsmasq" /tmp/system.cfg`
>
> Una revisión que solo lea `uhmiptables.sh` ve el DNS de invitados como descartado; en un SSID de invitados de UniFi el AP lo responde antes. Para confirmarlo en un AP, ejecute por SSH, con las credenciales de dispositivo de *Settings → System → Device Authentication*: `grep -E "GUEST_DNS|REDIRECT_DNS|dnsmasq" /tmp/system.cfg`

#### Configuration

| Setting / Configuración | Rule | Regla |
|---|---|---|
| `UNIFI_HOTSPOT_ENABLED` | `true` selects **Hotspot**; `false` selects **Manual** (lowercase, no quotes). An empty value aborts the run with `UNIFI_HOTSPOT_ENABLED not set`. The daemon reads it at startup: restart `uhmd` after editing `uhm.env`. See «Config Reference (uhm.env)». | `true` selecciona **Hotspot**; `false` selecciona **Manual** (minúsculas, sin comillas). Un valor vacío aborta la ejecución con `UNIFI_HOTSPOT_ENABLED not set`. El daemon lo lee al arrancar: reinicie `uhmd` tras editar `uhm.env`. Ver «Config Reference (uhm.env)». |
| `UHM_ESSID` | SSID selected during installation to validate Hotspot configuration. It may be empty in **Manual**, including wired-only networks. It is not a client ESSID filter. | SSID seleccionado durante la instalación para validar la configuración de Hotspot. Puede estar vacío en **Manual**, incluidas las redes exclusivamente cableadas. No es un filtro por ESSID de los clientes. |

Wired-only installation (no SSIDs) / Instalación exclusivamente cableada (sin SSID):

```ini
UNIFI_HOTSPOT_ENABLED=false
UHM_ESSID=
```

### Install

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Clone the repository with <code>git clone</code> and run <code>uhmsetup.sh</code>. <br> <br> The installer takes care of: <ul> <li>Installing the missing dependencies.</li> <li>Detecting the DHCP backend.</li> <li>Deploying the UHM files.</li> <li>Running the interactive wizard to configure: <ul> <li>Hotspot IP range, given as two full addresses.</li> <li>UniFi credentials.</li> <li>UniFi controller, auto-detected through the API.</li> <li>SSID selection from the UniFi API, when available.</li> <li>Daemon poll interval and, with Hotspot, grace period.</li> <li>Optional managed MAC lists.</li> </ul> </li> <li>Configuring <code>logrotate</code>.</li> <li>Registering the <code>systemd</code> service.</li> <li>Registering the current cron task for project backups.</li> <li>Downloading and installing the shared watchdog <code>serviceswatch.sh</code>, replacing any existing copy.</li> </ul> Network values are not requested during the installation. <code>uhmsetup.sh</code> takes them from <code>/etc/pydhcp/pydhcp.env</code>. <br> <br> UHM manages one Network and one private IPv4 subnet through a single UniFi controller. The selected SSID is used to validate Hotspot mode and by tools that use <code>UHM_ESSID</code>. DHCP classification applies to the managed LAN. <br> <br> The installer automatically deploys the web interface without prompting, after preparing <code>apache2</code> and <code>libapache2-mod-php</code>. A web deployment failure stops installation. <br> <br> The installer does not install <code>uhmalert</code>. It is a separate module, installed afterwards with <code>sudo bash /etc/uhm/tools/uhmalert.sh --install</code>. Before running the installer, provide the required APT tools listed in Requirements. The installer checks those tools; it separately prepares <code>pydhcp</code> and installs missing <code>apache2</code>, <code>apache2-bin</code>, <code>apache2-data</code>, <code>apache2-doc</code>, <code>apache2-utils</code> and <code>libapache2-mod-php</code> packages, then reinstalls <code>apache2-doc</code>. <br> <br> If PyDHCP is already installed, UHM asks before running <code>pysetup.sh --update</code>. Otherwise, UHM downloads <code>pydhcp</code> when needed and runs its interactive installer. That installer asks whether to deploy WPAD/PAC (default Yes) and, if accepted, deploys it. Before continuing, UHM requires an active DHCP backend and loads the network settings from <code>/etc/pydhcp/pydhcp.env</code>.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Clona el repositorio con <code>git clone</code> y ejecuta <code>uhmsetup.sh</code>. <br> <br> El instalador se encarga de: <ul> <li>Instalar las dependencias que falten.</li> <li>Detectar el servidor DHCP.</li> <li>Desplegar los archivos de UHM.</li> <li>Iniciar el asistente interactivo para configurar: <ul> <li>Rango IP del hotspot, indicando las dos direcciones completas.</li> <li>Credenciales de UniFi.</li> <li>Controlador UniFi, autodetectado mediante la API.</li> <li>Selección de SSID mediante la API de UniFi, si hay alguno disponible.</li> <li>Intervalo de sondeo del demonio y, con Hotspot, período de gracia.</li> <li>Listas opcionales de MAC gestionadas.</li> </ul> </li> <li>Configurar <code>logrotate</code>.</li> <li>Registrar el servicio <code>systemd</code>.</li> <li>Registrar la tarea actual de cron para los respaldos del proyecto.</li> <li>Descargar e instalar el vigilante compartido <code>serviceswatch.sh</code>, y reemplazar la copia existente.</li> </ul> Los valores de red no se solicitan durante la instalación. <code>uhmsetup.sh</code> los obtiene de <code>/etc/pydhcp/pydhcp.env</code>. <br> <br> UHM administra una sola Network y una subred IPv4 privada mediante un único controlador UniFi. El SSID seleccionado se usa para validar el modo Hotspot y en las herramientas que consultan <code>UHM_ESSID</code>. La clasificación DHCP se aplica a la LAN administrada. <br> <br> El instalador despliega automáticamente la interfaz web sin preguntar, después de preparar <code>apache2</code> y <code>libapache2-mod-php</code>. Un fallo del despliegue web detiene la instalación. <br> <br> El instalador no instala <code>uhmalert</code>. Es un módulo aparte, que se instala después con <code>sudo bash /etc/uhm/tools/uhmalert.sh --install</code>. Antes de instalar, prepare las herramientas APT indicadas en Requirements. El instalador verifica esas herramientas; por separado prepara <code>pydhcp</code> e instala los paquetes ausentes <code>apache2</code>, <code>apache2-bin</code>, <code>apache2-data</code>, <code>apache2-doc</code>, <code>apache2-utils</code> y <code>libapache2-mod-php</code>, y después reinstala <code>apache2-doc</code>. <br> <br> Si PyDHCP ya está instalado, UHM pregunta antes de ejecutar <code>pysetup.sh --update</code>. En caso contrario, UHM descarga <code>pydhcp</code> cuando sea necesario y ejecuta su instalador interactivo. Ese instalador pregunta si se despliega WPAD/PAC (por defecto, Sí) y, si se acepta, lo despliega. Antes de continuar, UHM exige un backend DHCP activo y carga la configuración de red desde <code>/etc/pydhcp/pydhcp.env</code>.
    </td>
  </tr>
</table>

#### Installation behavior

| Aspect | Description | Descripción |
|---|---|---|
| Network selection | It asks for WAN first, then LAN among the remaining candidates, even when only one remains. A caller can provide <code>UHM_WAN_IFACE</code>, <code>UHM_LAN_IFACE</code> and <code>UHM_SERVER_IP</code>. Received interfaces must be eligible and distinct. WAN is saved in <code>uhm.env</code>; LAN and its selected IPv4 must match pydhcp's configuration. | Pregunta WAN primero y después LAN entre las candidatas restantes, aunque solo quede una. Otro instalador puede proporcionar <code>UHM_WAN_IFACE</code>, <code>UHM_LAN_IFACE</code> y <code>UHM_SERVER_IP</code>. Las interfaces recibidas deben ser candidatas válidas y distintas. WAN se guarda en <code>uhm.env</code>; LAN y su IPv4 seleccionada deben coincidir con la configuración de pydhcp. |
| Conflict checks | Before installing, the script checks for conflicting software. It stops if it finds another DHCP or web server (<code>isc-dhcp-server</code>, <code>kea-dhcp4-server</code>, <code>udhcpd</code>, <code>nginx</code>, <code>lighttpd</code>, or <code>caddy</code>), <code>firewalld</code>, or an active <code>ufw</code>. It only warns about <code>dnsmasq</code>. <code>apache2</code>, <code>pydhcp</code>, and <code>squid</code> are not conflicts: UHM installs <code>apache2</code>, uses <code>pydhcp</code> as its DHCP backend, and the reference firewall rules expect <code>squid</code>. | Antes de instalar, el script busca programas que podrían entrar en conflicto. Si encuentra otro servidor DHCP o web (<code>isc-dhcp-server</code>, <code>kea-dhcp4-server</code>, <code>udhcpd</code>, <code>nginx</code>, <code>lighttpd</code> o <code>caddy</code>), <code>firewalld</code> o un <code>ufw</code> activo, detiene la instalación. Si encuentra <code>dnsmasq</code>, solo muestra una advertencia. <code>apache2</code>, <code>pydhcp</code> y <code>squid</code> no se consideran conflictos: UHM instala <code>apache2</code>, usa <code>pydhcp</code> como servidor DHCP y las reglas de firewall de referencia contemplan <code>squid</code>. |
| Dependencies and deployment | The installer installs the missing APT dependencies: `python3-yaml`, `curl`, `jq`, `iptables`, `ipset`, `python3`, `openssl`, `coreutils`, `util-linux`, `iproute2`, `cron`, `grep`, `sed`, `systemd`, `libc-bin`, `findutils`, `procps`, `logrotate`, `git`, `zip`, `unzip`, `expect`, `gzip`, `diffutils`, `arptables`, `ebtables`, `kmod`, `ulogd2`, `unbound`, `sudo`. <br> <br> Installation checks for an interface with IPv4 and for internet access before package installation, even when all APT dependencies are installed. If the installation of a package fails, the installer aborts. The installer separately prepares `pydhcp` and Apache; it aborts if that preparation fails or `pydhcpd` remains inactive. <br> <br> `uhm.env` holds only UHM's own variables. The network configuration of `pydhcp` stays in `pydhcp.env`. Components that use DHCP network keys read `pydhcp.env` first and `uhm.env` afterwards. Tools that need only UHM settings read `uhm.env`. This way any change made in `pydhcp.env` reaches UHM without reinstalling it, and the same variable is never stored in both files. <br> <br> The installer deploys: <ul> <li>`uhmd.sh`, `uhmreload.sh` and `uhmleases.sh` to `/etc/uhm/core/`.</li> <li>`serviceswatch.sh`, downloaded from vault, to `/etc/scr/`, replacing any existing copy.</li> <li>The optional tools to `/etc/uhm/tools/`.</li> <li>`uhmd.service` to `/etc/systemd/system/`.</li> </ul> It then enables and starts the service with `systemctl enable` and `systemctl restart uhmd`. <br> <br> No UHM file is copied to `/etc/pydhcp`. | El instalador instala las dependencias APT que falten: `python3-yaml`, `curl`, `jq`, `iptables`, `ipset`, `python3`, `openssl`, `coreutils`, `util-linux`, `iproute2`, `cron`, `grep`, `sed`, `systemd`, `libc-bin`, `findutils`, `procps`, `logrotate`, `git`, `zip`, `unzip`, `expect`, `gzip`, `diffutils`, `arptables`, `ebtables`, `kmod`, `ulogd2`, `unbound`, `sudo`. <br> <br> Antes de instalar paquetes, la instalación comprueba que haya una interfaz con IPv4 y acceso a internet, incluso si todas las dependencias APT ya están instaladas. Si la instalación de un paquete falla, el instalador aborta. El instalador prepara por separado `pydhcp` y Apache; aborta si esa preparación falla o `pydhcpd` continúa inactivo. <br> <br> `uhm.env` contiene únicamente las variables propias de UHM. La configuración de red de `pydhcp` permanece en `pydhcp.env`. Los componentes que utilizan claves de red DHCP consultan primero `pydhcp.env` y después `uhm.env`. Las herramientas que solo necesitan ajustes propios consultan `uhm.env`. De esta forma, cualquier cambio realizado en `pydhcp.env` queda disponible para UHM sin necesidad de reinstalarlo, y una misma variable no se almacena en ambos archivos. <br> <br> El instalador despliega: <ul> <li>`uhmd.sh`, `uhmreload.sh` y `uhmleases.sh` en `/etc/uhm/core/`.</li> <li>`serviceswatch.sh`, descargado de vault, en `/etc/scr/`, y reemplaza la copia existente.</li> <li>Las herramientas opcionales en `/etc/uhm/tools/`.</li> <li>`uhmd.service` en `/etc/systemd/system/`.</li> </ul> Después habilita e inicia el servicio mediante `systemctl enable` y `systemctl restart uhmd`. <br> <br> No se copian archivos de UHM a `/etc/pydhcp`. |
| Existing configurations | Before installing packages, UHM lists the existing files it will change. Enter or Yes accepts `[Y/n]`. No cancels the installation. UHM calls `pysetup.sh --install` if PyDHCP is absent. If its configuration and daemon files exist, UHM asks `[Y/n]` before calling `pysetup.sh --update`. This can briefly interrupt DHCP. UHM starts `pydhcpd` if it remains stopped after the update. An incomplete PyDHCP installation stops UHM. If its sources are absent, UHM needs Git to fetch them before installing its own packages. UHM backs up existing files before editing them. | Antes de instalar paquetes, UHM enumera los archivos existentes que cambiará. Enter o Sí acepta `[Y/n]`. No cancela la instalación. Si PyDHCP falta, UHM llama a `pysetup.sh --install`. Si existen sus archivos de configuración y del daemon, UHM pregunta `[Y/n]` antes de llamar a `pysetup.sh --update`. Esto puede interrumpir el servicio DHCP brevemente. UHM inicia `pydhcpd` si sigue detenido después de actualizar. Una instalación incompleta de PyDHCP detiene UHM. Si faltan sus fuentes, UHM necesita Git para obtenerlas antes de instalar sus propios paquetes. UHM respalda los archivos existentes antes de editarlos. |
| Daemon service | **systemd service** <br> <br> `uhmd.service` runs UHM's main loop. The daemon waits `POLL_INTERVAL` seconds after each complete cycle. The default is 20, configured in `uhm.env`. <br> <br> No cron entry runs the reload. The daemon itself runs the safety-net reload when it applies. | **Servicio systemd** <br> <br> `uhmd.service` ejecuta el ciclo principal de UHM. El daemon espera `POLL_INTERVAL` segundos después de cada ciclo completo. El valor predeterminado es 20 y se configura en `uhm.env`. <br> <br> Ninguna entrada de cron ejecuta el reload. El propio daemon ejecuta internamente el reload de seguridad cuando corresponde. |
| Controller and SSID discovery | **Controller and SSID resolution** <br> <br> UHM uses one UniFi controller and the installer selects one SSID for tools that use `UHM_ESSID`. For that reason, neither of them is entered by hand as free text. <br> <br> **UniFi controller** <br> <br> The installer uses `SERVER_IP`, taken from `pydhcp.env` and corresponding to the host's own LAN IP, to probe ports `8443` and `11443` with the UniFi credentials entered during the installation. <br> <br> If it finds the controller, it uses that connection directly. If it does not find it, the installation aborts. In that case, check the credentials and confirm that the UniFi controller is running on this same host before running the installation again. <br> <br> **SSID selection** <br> <br> The installer queries `rest/wlanconf` for the selected site. It requires a single JSON document with `meta.rc` equal to `ok` and a `data` array. It skips entries whose names are missing, empty, non-string or contain a line feed. <ul> <li>If there is a single SSID, it selects it automatically.</li> <li>If there are several, it shows a numbered menu so the administrator selects the SSID for the managed Network; Enter selects the first one.</li> <li>If no usable SSID remains, the installer warns, leaves `UHM_ESSID` empty and selects Manual mode automatically. Hotspot mode requires a configured SSID.</li> </ul> The SSID is not entered as free text. This prevents typing errors and guarantees that the value used by UHM matches exactly the one configured in UniFi. | **Resolución del controlador y del SSID** <br> <br> UHM usa un controlador UniFi y el instalador selecciona un SSID para las herramientas que usan `UHM_ESSID`. Por esta razón, ninguno de los dos se introduce manualmente como texto libre. <br> <br> **Controlador UniFi** <br> <br> El instalador utiliza `SERVER_IP`, obtenido de `pydhcp.env` y correspondiente a la IP LAN del propio host, para probar los puertos `8443` y `11443` con las credenciales de UniFi introducidas durante la instalación. <br> <br> Si encuentra el controlador, utiliza esa conexión directamente. Si no lo encuentra, la instalación se aborta. En ese caso, revise las credenciales y confirme que el controlador UniFi esté ejecutándose en este mismo host antes de volver a ejecutar la instalación. <br> <br> **Selección del SSID** <br> <br> El instalador consulta `rest/wlanconf` para el sitio elegido. Exige un único documento JSON con `meta.rc` igual a `ok` y una lista en `data`. Omite las entradas sin nombre, con nombre vacío, de tipo distinto de texto o con un salto de línea (LF). <ul> <li>Si existe un solo SSID, lo selecciona automáticamente.</li> <li>Si existen varios, muestra un menú numerado para que el administrador seleccione el SSID de la Network administrada; Enter elige el primero.</li> <li>Si no queda ningún SSID utilizable, el instalador avisa, deja `UHM_ESSID` vacío y selecciona el modo Manual automáticamente. El modo Hotspot exige un SSID configurado.</li> </ul> El SSID no se introduce como texto libre. Esto evita errores de escritura y garantiza que el valor utilizado por UHM coincida exactamente con el configurado en UniFi. |
| Periodic reconciliation | **Purpose of the daemon** <br> <br> The daemon keeps the ACL lists up to date and guarantees that the reload chain stays active even when no client is connected. <br> <br> On every cycle, `uhmd.sh` checks how much time has passed since the last reload. If more than `RELOAD_SAFETY_INTERVAL_SECONDS` have elapsed —3600 seconds by default, that is, one hour— it forces a reload even if no ACL has changed. <br> <br> This periodic reload lets the grace entries that have expired move to `blockdhcp.txt` even on an idle network, where no new client would normally trigger a reload. <br> <br> `uhmd.sh` invokes `uhmreload.sh`, and `uhmhotspot.sh` also invokes it from menu option 4. There is no cron entry to run the reload. | **Propósito del daemon** <br> <br> El daemon mantiene actualizadas las listas ACL y garantiza que la cadena de reload continúe activa incluso cuando no hay clientes conectados. <br> <br> En cada ciclo, `uhmd.sh` comprueba cuánto tiempo ha pasado desde el último reload. Si han transcurrido más de `RELOAD_SAFETY_INTERVAL_SECONDS` —3600 segundos por defecto, es decir, una hora— fuerza un reload aunque ninguna ACL haya cambiado. <br> <br> Este reload periódico permite que las entradas de gracia que hayan expirado pasen a `blockdhcp.txt` incluso en una red sin actividad, donde ningún cliente nuevo provocaría normalmente un reload. <br> <br> `uhmd.sh` invoca `uhmreload.sh`, y `uhmhotspot.sh` también lo invoca desde la opción 4 del menú. No existe ninguna entrada de cron para ejecutar el reload. |

#### Service checks

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Verify the daemon status with:
    </td>
    <td style="width: 50%; vertical-align: top;">
      Verifique el estado del daemon con:
    </td>
  </tr>
</table>

```bash
systemctl status uhmd
journalctl -u uhmd -f
```

### Update

| Aspect | Description | Descripción |
|---|---|---|
| Hotspot mode before update / Modo Hotspot antes de actualizar | Set `UNIFI_HOTSPOT_ENABLED=true` or `false` in the installed `uhm.env` before running `--update`. Adapt any customized firewall to the same setting. | Defina `UNIFI_HOTSPOT_ENABLED=true` o `false` en el `uhm.env` instalado antes de ejecutar `--update`. Adapte el firewall personalizado a la misma clave. |
| Update scope | <ul><li>The update replaces program files and refreshes the logrotate policy. It preserves existing ACL contents and configured values in `uhm.env`; the backup may repair that file's owner and permissions as described below.</li><li>It repairs the owner and mode of `/etc/acl/` and `/etc/uhm/acl/` and its lists, as set by the installation, without rewriting their content. It does the same for `/var/log/uhm.log` and its rotated copies.</li><li>Files that are updated: <ul> <li>The whole content of `core/`: <ul> <li>`uhmd.sh`</li> <li>`uhmreload.sh`</li> <li>`uhmleases.sh`</li> </ul> </li> <li>`/etc/scr/serviceswatch.sh`</li> <li>`/etc/systemd/system/uhmd.service`</li> <li>All the scripts in `tools/`: <ul> <li>`uhmenv.sh`</li> <li>`uhmhotspot.sh`</li> <li>`uhmalert.sh`</li> <li>`uhmtool.sh`</li> <li>`uhmbk.sh`</li> </ul> </li> <li>The web panel files, when the panel is installed</li> </ul> `fw/uhmiptables.sh` and `fw/toggles.conf` are deployed only when they do not exist in the installation.</li><li>Files and data that are not overwritten: <ul> <li>`uhm.env`</li> <li>`/etc/uhm/acl/`: <ul> <li>`uhm-auth.txt`</li> <li>`uhm-queue.txt`</li> <li>`uhm-grace.txt`</li> </ul> </li> <li>`fw/uhmiptables.sh` and `fw/toggles.conf`, if they already exist.</li> </ul> The existing contents of these files are preserved. Metadata checks performed by the backup are described below.</li></ul> | <ul><li>La actualización reemplaza archivos del programa y renueva la política de logrotate. Conserva el contenido ACL existente y los valores configurados en `uhm.env`; el respaldo puede corregir el propietario y los permisos de ese archivo como se describe abajo.</li><li>Repara el propietario y los permisos de `/etc/acl/` y de `/etc/uhm/acl/` y sus listas, como los fija la instalación, sin reescribir su contenido. Hace lo mismo con `/var/log/uhm.log` y sus copias rotadas.</li><li>Archivos que se actualizan: <ul> <li>Todo el contenido de `core/`: <ul> <li>`uhmd.sh`</li> <li>`uhmreload.sh`</li> <li>`uhmleases.sh`</li> </ul> </li> <li>`/etc/scr/serviceswatch.sh`</li> <li>`/etc/systemd/system/uhmd.service`</li> <li>Todos los scripts de `tools/`: <ul> <li>`uhmenv.sh`</li> <li>`uhmhotspot.sh`</li> <li>`uhmalert.sh`</li> <li>`uhmtool.sh`</li> <li>`uhmbk.sh`</li> </ul> </li> <li>Los archivos del panel web, cuando el panel está instalado</li> </ul> `fw/uhmiptables.sh` y `fw/toggles.conf` solo se despliegan cuando no existen en la instalación.</li><li>Archivos y datos que no se sobrescriben: <ul> <li>`uhm.env`</li> <li>`/etc/uhm/acl/`: <ul> <li>`uhm-auth.txt`</li> <li>`uhm-queue.txt`</li> <li>`uhm-grace.txt`</li> </ul> </li> <li>`fw/uhmiptables.sh` y `fw/toggles.conf`, si ya existen.</li> </ul> El contenido existente de estos archivos se conserva. Las comprobaciones de metadatos realizadas por el respaldo se describen abajo.</li></ul> |
| Missing files and configuration | <ul><li>A missing ACL data file is copied from its template and logged as `INFO: updated <file>`. The `logrotate` policy is rewritten on every update: weekly rotation, seven archives and delayed compression. If it was missing, a `WARNING` is logged before writing the full policy. A missing `uhmiptables.sh` or `toggles.conf` is deployed again.</li><li>The update preserves the values in `uhm.env` and does not recreate it. Before replacing code, the mandatory `uhmbk.sh` backup checks that it exists, repairs its owner and mode when needed, and validates `BACKUP_DIR`. A failure aborts the update. This is not a complete validation of every component key.</li></ul> | <ul><li>Un archivo de datos ACL ausente se copia desde su plantilla y se registra como `INFO: updated <archivo>`. La política de `logrotate` se reescribe en cada actualización: rotación semanal, siete archivos y compresión diferida. Si faltaba, se registra un `WARNING` antes de escribir la política completa. Si falta `uhmiptables.sh` o `toggles.conf`, se despliega nuevamente.</li><li>La actualización conserva los valores de `uhm.env` y no lo recrea. Antes de reemplazar código, el respaldo obligatorio con `uhmbk.sh` comprueba su existencia, corrige el propietario y los permisos cuando corresponde, y valida `BACKUP_DIR`. Un fallo aborta la actualización. Esto no valida todas las claves de cada componente.</li></ul> |
| Service handling | The update pauses project cron and stops `uhmd`, installed `uhmalert`, and Apache when the web interface is installed. It verifies all stops. After replacement, it regenerates cron and resumes previously active services. PyDHCP is a separate project and is not stopped. | La actualización pausa cron y detiene `uhmd`, `uhmalert` instalado y Apache cuando existe la interfaz web. Comprueba todas las detenciones. Después del reemplazo, regenera cron y reanuda los servicios previamente activos. PyDHCP es otro proyecto y no se detiene. |
| Reload scheduling | Safety-net reload remains internal to the daemon. The installer regenerates the minute watchdog and monthly backup tasks. | El reload preventivo permanece dentro del demonio. El instalador regenera las tareas del watchdog por minuto y del respaldo mensual. |
| Required backup | <ul><li>**Backup beforehand**</li><li>Before overwriting any file, the update runs `uhmbk.sh`.</li><li>The backup writes a ZIP of `/etc/uhm` and the other paths listed in Backups to: <br> `/etc/bak/uhm/uhmbk_<YYYYMMDD_HHMMSS>.zip`</li><li>The update requires a successful backup. If `uhmbk.sh` is missing, is not readable, or fails, the update aborts before pausing services or replacing program files.</li></ul> | <ul><li>**Copia de seguridad previa**</li><li>Antes de sobrescribir cualquier archivo, la actualización ejecuta `uhmbk.sh`.</li><li>La copia de seguridad genera un ZIP de `/etc/uhm` y las demás rutas enumeradas en Backups, en: <br> `/etc/bak/uhm/uhmbk_<AAAAMMDD_HHMMSS>.zip`</li><li>La actualización exige un respaldo exitoso. Si `uhmbk.sh` falta, no es legible o falla, la actualización aborta antes de pausar servicios o reemplazar archivos del programa.</li></ul> |

#### Update checks

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">When the web panel is installed, update checks Apache port <code>4048</code>, adds a missing <code>Listen</code>, aligns the installed VirtualHost port and validates Apache before resuming services. It does not install an absent panel.</td>
    <td style="width: 50%; vertical-align: top;">Si el panel web está instalado, la actualización comprueba el puerto <code>4048</code>, añade el <code>Listen</code> ausente, ajusta el puerto del VirtualHost instalado y valida Apache antes de reanudar los servicios. No instala un panel ausente.</td>
  </tr>
</table>

| Step | Description | Descripción |
|---|---|---|
| Before copying | The installer checks all required source files and destinations, write access, available space, immutable attributes and relevant locks. | El instalador comprueba todos los orígenes y destinos, escritura, espacio disponible, atributos inmutables y bloqueos relevantes. |
| Backup | The installer invokes `uhmbk.sh`. If `uhmbk.sh` fails, the installer aborts before pausing consumers or replacing files, without writing `done`. | El instalador invoca `uhmbk.sh`. Si `uhmbk.sh` falla, el instalador aborta antes de pausar procesos o reemplazar archivos, sin escribir `done`. |
| Pause | The installer pauses its cron file and stops affected services and daemons. It verifies they have stopped and waits for running jobs before replacing files. If a pause fails before any replacement, the installer attempts to resume the previous consumers and schedule. | El instalador pausa su archivo cron y detiene los servicios y demonios afectados. Comprueba su detención y espera que terminen las tareas en ejecución antes de reemplazar archivos. Si falla una pausa antes de reemplazar archivos, el instalador intenta reanudar los procesos y la programación anteriores. |
| Copy | The installer repeats the checks immediately before copying. It verifies every replacement and its file contents. If a replacement fails, it aborts without `done`; it does not resume the consumers or restore the backup. The paused schedule remains at `/etc/cron.d/uhm.update-disabled`. | El instalador repite las comprobaciones inmediatamente antes de copiar. Comprueba cada reemplazo y el contenido copiado. Si falla un reemplazo, aborta sin `done`; no reanuda los procesos ni restaura el respaldo. La programación pausada permanece en `/etc/cron.d/uhm.update-disabled`. |
| Finish | The installer regenerates its complete cron file and resumes the consumers that were active. It writes `done` only after successful completion. | El instalador regenera su archivo cron completo y reanuda los procesos que estaban activos. Escribe `done` únicamente si termina correctamente. |

### Remove

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      The installer also allows UHM to be uninstalled.
    </td>
    <td style="width: 50%; vertical-align: top;">
      El instalador también permite desinstalar UHM.
    </td>
  </tr>
</table>

| Description | Descripción |
|---|---|
| Before starting, it shows a detailed warning listing what will be removed. It requires <b>two confirmations</b>: first, confirmation to proceed; then, typing <code>YES</code> in uppercase. Only after both confirmations does it attempt the required backup and removal. | Antes de comenzar, muestra una advertencia detallada con todo lo que será eliminado. Exige <b>dos confirmaciones</b>: primero, aceptar continuar; después, escribir <code>YES</code> en mayúsculas. Solo tras ambas confirmaciones intenta el respaldo obligatorio y la eliminación. |
| The uninstall removes every file, service, configuration and other component belonging to UHM. | La desinstalación elimina todos los archivos, servicios, configuraciones y demás componentes propios de UHM. |
| <ul><li>The APT dependencies used by UHM (<code>curl</code>, <code>jq</code>, <code>iptables</code>, <code>ipset</code>, etc.) are <b>not</b> uninstalled.</li><li>The firewall rules and the ipsets created for UHM are <b>not</b> removed automatically either. They must be cleaned by hand, following the instructions included at the end of the removal summary.</li></ul> | <ul><li>Las dependencias APT utilizadas por UHM (<code>curl</code>, <code>jq</code>, <code>iptables</code>, <code>ipset</code>, etc.) <b>no se desinstalan</b>.</li><li>Las reglas de firewall y los ipsets creados para UHM <b>tampoco se eliminan automáticamente</b>. Deben limpiarse manualmente siguiendo las instrucciones incluidas al final del resumen de desinstalación.</li></ul> |

#### Uninstaller actions

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      After the two initial confirmations, the uninstaller performs these actions:
      <ul><li>Stop and disable <code>uhmd.service</code> and remove <code>/etc/systemd/system/uhmd.service</code></li><li>Remove <code>/etc/cron.d/uhm</code> and <code>/etc/cron.d/uhm.update-disabled</code></li><li>Stop, disable and remove <code>uhmalert.service</code> if installed</li><li>Keep <code>serviceswatch.sh</code>, the shared services watchdog</li><li>Remove the web interface: <code>/var/www/uhm</code>, its vhost, its sudo rule and its <code>Listen</code> directives, if installed</li><li>Remove <code>/etc/logrotate.d/uhm</code></li><li>Remove <code>/etc/uhm/</code> and <strong>all its contents</strong> including <code>uhm.env</code>, ACL files and your <code>uhmiptables.sh</code></li><li>Remove <code>/var/log/uhm.log</code>, rotated archives, <code>/var/log/uhmhotspot.log</code>, <code>/var/log/uhmleases-failure.trace</code> and <code>/var/log/uhmiptables-failure.trace</code></li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      Tras las dos confirmaciones iniciales, el desinstalador realiza estas acciones:
      <ul><li>Detiene y deshabilita <code>uhmd.service</code> y elimina <code>/etc/systemd/system/uhmd.service</code></li><li>Elimina <code>/etc/cron.d/uhm</code> y <code>/etc/cron.d/uhm.update-disabled</code></li><li>Detiene, deshabilita y elimina <code>uhmalert.service</code> si está instalado</li><li>Conserva <code>serviceswatch.sh</code>, el vigilante de servicios compartido</li><li>Elimina la interfaz web: <code>/var/www/uhm</code>, su vhost, su regla de sudo y sus directivas <code>Listen</code>, si está instalada</li><li>Elimina <code>/etc/logrotate.d/uhm</code></li><li>Elimina <code>/etc/uhm/</code> y <strong>todo su contenido</strong>, incluyendo <code>uhm.env</code>, archivos ACL y su <code>uhmiptables.sh</code></li><li>Elimina <code>/var/log/uhm.log</code>, los archivos rotados, <code>/var/log/uhmhotspot.log</code>, <code>/var/log/uhmleases-failure.trace</code> y <code>/var/log/uhmiptables-failure.trace</code></li></ul>
    </td>
  </tr>
</table>

### Files

| Path | Description | Descripción |
|---|---|---|
| `/etc/uhm/core/uhmd.sh` | Main daemon | Daemon principal |
| `/etc/systemd/system/uhmd.service` | Systemd service unit | Unidad de servicio systemd |
| `/etc/uhm/core/uhmreload.sh` | Reload coordinator | Script coordinador de recargas |
| `/etc/uhm/core/uhmleases.sh` | Hotspot-aware DHCP lease manager | Gestor de concesiones DHCP para el hotspot |
| `/etc/uhm/tools/uhmhotspot.sh` | Client and voucher management for Hotspot mode only | Gestión de clientes y vouchers exclusiva del modo Hotspot |
| `/etc/uhm/uhm.env` | Configuration (IPs, credentials, ports) | Configuración |
| `/etc/uhm/acl/uhm-grace.txt` | Grace-period clients (no voucher yet) — list operated by the daemon, not by the administrator; do not edit its contents manually | Clientes en período de gracia — lista operada por el daemon, no por el administrador; no debe editarse su contenido manualmente |
| `/etc/uhm/acl/uhm-auth.txt` | Authorized clients (active voucher) — list operated by the daemon, not by the administrator; do not edit its contents manually | Autorizados — lista operada por el daemon, no por el administrador; no debe editarse su contenido manualmente |
| `/etc/uhm/acl/uhm-queue.txt` | Lease removal queue — path set by the `UHM_QUEUE` config variable; internal working file for `uhmd.sh`/`uhmleases.sh`, not an ACL — do not edit its contents manually | Cola de remociones de leases — la ruta la fija la variable de configuración `UHM_QUEUE`; archivo de trabajo interno de `uhmd.sh`/`uhmleases.sh`, no es una ACL — no debe editarse su contenido manualmente |
| `/var/log/uhm.log` | Log file (unified) | Archivo de log (unificado) |
| `uhmsetup.log` | Installer log, written in the directory containing `uhmsetup.sh` and rewritten on each run. Kept out of `/var/log/uhm.log` so install, update and remove runs never mix with daily operation — and so their `WARNING`/`ERROR` lines never reach `uhmalert.sh`, which pushes a notification for every one it finds in `uhm.log` | Log del instalador, escrito en el directorio que contiene `uhmsetup.sh` y reescrito en cada corrida. Se mantiene fuera de `/var/log/uhm.log` para que las corridas de instalación, actualización y desinstalación no se mezclen con la operación diaria — y para que sus líneas `WARNING`/`ERROR` nunca lleguen a `uhmalert.sh`, que envía una notificación por cada una que encuentra en `uhm.log` |
| `/etc/logrotate.d/uhm` | Logrotate config | Config de logrotate |
| `/etc/scr/serviceswatch.sh` | Services watchdog shared with PyDHCP, Proxymon and SMBStack; its task is `/etc/cron.d/serviceswatch` | Vigilante de servicios compartido con PyDHCP, Proxymon y SMBStack; su tarea es `/etc/cron.d/serviceswatch` |
| `/run/serviceswatch/` | Watchdog recovery-attempt timestamps — cleared on reboot, not persistent | Marcas de tiempo de intentos de recuperación del vigilante — se limpian en cada reinicio, no persisten |
| `/etc/uhm/tools/uhmtool.sh` | JSON data provider for ACLView, ToolView and FWView | Proveedor de datos JSON de ACLView, ToolView y FWView |
| `/var/www/uhm/` | Web interface | Interfaz web |
| `/etc/apache2/sites-available/uhmweb.conf` | Apache VirtualHost on port 4048 | VirtualHost de Apache en el puerto 4048 |
| `/etc/sudoers.d/uhmweb` | Sudo rule for `www-data` | Regla de sudo para `www-data` |
| `/etc/cron.d/uhm` | Cron file of the project. Written by `uhmsetup.sh` with the `uhmbk.sh` entry; removed by `uhmsetup.sh --uninstall` | Archivo de cron del proyecto. Lo escribe `uhmsetup.sh` con la entrada de `uhmbk.sh`; lo elimina `uhmsetup.sh --uninstall` |
| `/etc/uhm/tools/uhmbk.sh` | Project backup tool, with its own monthly cron entry | Herramienta de respaldo del proyecto, con su propia entrada mensual de cron |
| `/etc/uhm/tools/uhmalert.sh` | Alert sender: watches `uhm.log` and pushes a notification per `WARNING`/`ERROR` | Emisor de alertas: vigila `uhm.log` y envía una notificación por cada `WARNING`/`ERROR` |
| `/etc/systemd/system/uhmalert.service` | Systemd unit for the alert sender. Created by `uhmalert.sh` itself, not by the installer; `uhmsetup.sh --uninstall` deletes it if present | Unidad systemd del emisor de alertas. La crea `uhmalert.sh`, no el instalador; `uhmsetup.sh --uninstall` la elimina si existe |
| `/etc/uhm/fw/uhmiptables.sh` | Firewall ruleset. Deployed only when absent | Reglas de firewall. Se despliega solo si falta |
| `/etc/uhm/fw/toggles.conf` | Firewall switches, edited from FWView. Deployed only when absent | Interruptores del firewall, editados desde FWView. Se despliega solo si falta |

### Backups

| Aspect | Description | Descripción |
|---|---|---|
| Backup purposes | <ul><li>UHM uses two kinds of backup, with different purposes and rules.</li><li>The purpose determines the kind of backup, regardless of copy count or retention time.</li><li>The project backup copies the listed deployment paths for the administrator. The routine-operation backup copies one specific file before modification, allowing recovery if the change fails.</li></ul> | <ul><li>UHM utiliza dos tipos de respaldo, con propósitos y reglas diferentes.</li><li>El propósito determina el tipo de respaldo, independientemente del número de copias o su conservación.</li><li>El respaldo del proyecto copia las rutas de despliegue enumeradas para el administrador. El respaldo de operación rutinaria copia un archivo específico antes de modificarlo, permitiendo recuperarlo si falla el cambio.</li></ul> |
| Project backup | `uhmbk.sh` creates `uhmbk_<TIMESTAMP>.zip` in `BACKUP_DIR`, which must be `/etc/bak/uhm`. It archives `/etc/uhm`, the `uhmd` and `uhmalert` units, `uhmweb.conf`, Apache `ports.conf`, the `uhmweb` sudo rule, UHM logrotate and cron files, and `/var/www/uhm`. Missing paths are skipped. Archive paths are relative to `/`. The directory is exclusive to `uhmbk.sh`. After publishing the ZIP, the script deletes every entry whose name does not match `uhmbk_YYYYMMDD_HHMMSS.zip` and keeps the three most recent archives. Any other `BACKUP_DIR` value aborts the script before anything is created, written or deleted. | `uhmbk.sh` crea `uhmbk_<TIMESTAMP>.zip` en `BACKUP_DIR`, que debe ser `/etc/bak/uhm`. Respalda `/etc/uhm`, las unidades `uhmd` y `uhmalert`, `uhmweb.conf`, `ports.conf` de Apache, la regla sudo `uhmweb`, logrotate y cron de UHM, y `/var/www/uhm`. Omite las rutas ausentes. Las rutas del comprimido son relativas a `/`. El directorio es exclusivo de `uhmbk.sh`. Tras publicar el ZIP, el script elimina las entradas cuyos nombres no coincidan con `uhmbk_YYYYMMDD_HHMMSS.zip` y conserva los tres respaldos más recientes. Cualquier otro valor de `BACKUP_DIR` detiene el script antes de crear, escribir o borrar nada. |
| Routine-operation backup | <ul><li>**Routine-operation backup**</li><li>It is a copy of one specific file that a script makes right before modifying it. Its purpose is to allow that change to be undone if needed.</li><li>It is stored next to the original file, with the `.bak` extension: <br> `<file>.bak`</li><li>Only one copy is kept. The installer does not replace an existing `.bak`, so it holds the file from before the first installation. `uhmleases.sh` does replace `pydhcpd.conf.bak` on every change.</li></ul> | <ul><li>**Copia previa a una modificación**</li><li>Es una copia de un archivo concreto que un script realiza inmediatamente antes de modificarlo. Su finalidad es permitir deshacer ese cambio si fuera necesario.</li><li>Se guarda junto al archivo original, con la extensión `.bak`: <br> `<archivo>.bak`</li><li>Solo se conserva una copia. El instalador no reemplaza un `.bak` que ya existe, así que guarda el archivo anterior a la primera instalación. `uhmleases.sh` sí reemplaza `pydhcpd.conf.bak` en cada cambio.</li></ul> |
| Log rotation | Project log: `/var/log/uhm.log`. Installation and update configure weekly rotation in `/etc/logrotate.d/uhm`, keeping seven previous files plus the active log. Compression starts on the next rotation. Empty logs are not rotated; missing logs are tolerated. Apache is set to `weekly`, `rotate 7` after saving a `.bak` copy; Squid keeps its own policy. | Log del proyecto: `/var/log/uhm.log`. La instalación y la actualización configuran rotación semanal en `/etc/logrotate.d/uhm`. Se conservan siete archivos anteriores y el activo. La compresión comienza en la siguiente rotación. Los logs vacíos no se rotan; los ausentes se toleran. Apache se fija en `weekly`, `rotate 7` tras guardar una copia `.bak`; Squid conserva su propia política. |

| Path | Kind | Written by | Escrito por |
|---|---|---|---|
| `/etc/bak/uhm/uhmbk_<TIMESTAMP>.zip` | Project, up to 3 | `uhmbk.sh`, archiving `/etc/uhm` and `uhm`'s own systemd/Apache/logrotate files | `uhmbk.sh`, archivando `/etc/uhm` y los archivos propios de `uhm` en systemd/Apache/logrotate |

> **Note:** `BACKUP_DIR` must be `/etc/bak/uhm`. Do not store other files there, because `uhmbk.sh` deletes them. Back up PyDHCP separately with `pydhcp/tools/pybk.sh` (`/etc/bak/pydhcp`).
>
> **Nota:** `BACKUP_DIR` debe ser `/etc/bak/uhm`. No guarde otros archivos ahí, porque `uhmbk.sh` los elimina. Respalde PyDHCP por separado con `pydhcp/tools/pybk.sh` (`/etc/bak/pydhcp`).

| Command | Description | Descripción |
|---|---|---|
| `sudo bash /etc/uhm/tools/uhmbk.sh` | Create a backup now | Crear una copia ahora |
| `sudo bash /etc/uhm/tools/uhmbk.sh --install` | Register the `@monthly` cron entry | Registrar la entrada mensual en cron |
| `sudo bash /etc/uhm/tools/uhmbk.sh --uninstall` | Remove the cron entry, keeping the archives | Quitar la entrada de cron, conservando los archivos |
| `sudo bash /etc/uhm/tools/uhmbk.sh --restore` | Restore a backup chosen from the list | Restaurar una copia elegida de la lista |

#### Restore

| Description | Descripción |
|---|---|
| **Steps**. `--restore` lists the backups by date and asks you to choose one; Enter cancels. It shows what it replaces and asks you to type `RESTORE`. It then makes a new backup and stops if that fails. UHM must be installed. It works even if `uhm.env` is missing or damaged. | **Pasos**. `--restore` lista las copias por fecha y pide elegir una; Enter cancela. Muestra lo que reemplaza y pide escribir `RESTORE`. Después crea una copia nueva y se detiene si falla. UHM debe estar instalado. Funciona aunque `uhm.env` falte o esté dañado. |
| **Restored**. `/etc/uhm`, including `uhm.env` and the firewall files, the `uhmd` unit, and the logrotate and cron files. The UniFi address, user and password return to those of the backup. | **Se restaura**. `/etc/uhm`, incluidos `uhm.env` y los archivos del firewall, la unidad `uhmd` y los archivos de logrotate y cron. La dirección, el usuario y la contraseña de UniFi vuelven a los de la copia. |
| **Only if installed now**. The web panel, with its Apache site and its sudo rule, and the `uhmalert` unit. Otherwise they are skipped and reported. | **Solo si están instalados ahora**. El panel web, con su sitio de Apache y su regla de sudo, y la unidad `uhmalert`. Si no, se omiten y se informa. |
| **Not restored**. `uhmbk.sh`, the hotspot lists in `/etc/uhm/acl` and Apache's `ports.conf`. Files that exist now and are not in the backup are kept. | **No se restaura**. `uhmbk.sh`, las listas del hotspot en `/etc/uhm/acl` y `ports.conf` de Apache. Los archivos que existen hoy y no están en la copia se conservan. |
| **Refused**. A damaged backup, one with unexpected files, one whose `uhm.env` is invalid or has another `BACKUP_DIR`, one whose `WAN_IFACE` does not exist on this server, or one with an invalid sudo rule. | **Se rechaza**. Una copia dañada, una con archivos inesperados, una cuyo `uhm.env` es inválido o tiene otro `BACKUP_DIR`, una cuya `WAN_IFACE` no existe en este servidor, o una con una regla de sudo inválida. |
| **Interruption**. `uhmd` stops for a few seconds. If the restore fails after that, the message says what to do: repeat it, or choose a known good backup. After a failed restore the chosen backup is kept, so there can be more than three until the next one that ends well. | **Interrupción**. `uhmd` se detiene unos segundos. Si la restauración falla después, el mensaje indica qué hacer: repetirla o elegir una copia que haya funcionado. Tras una restauración fallida se conserva la copia elegida; puede haber más de tres hasta la siguiente que termine bien. |
| **After a failed update**. A failed `uhmsetup.sh --update` leaves the project cron file paused. `--restore` activates it again and starts Apache if the web panel is installed. Choose a backup made before the failure: one made during the pause does not include the cron file. `--restore` does not run while `uhmsetup.sh` is running. | **Después de una actualización fallida**. Un `uhmsetup.sh --update` fallido deja en pausa el archivo cron del proyecto. `--restore` lo activa de nuevo e inicia Apache si el panel web está instalado. Elija una copia anterior al fallo: una hecha durante la pausa no incluye el archivo cron. `--restore` no se ejecuta mientras `uhmsetup.sh` esté en marcha. |
| **uhmalert**. If it was installed after the backup, its keys are missing from the restored `uhm.env` and it does not start. Run `uhmalert.sh --install` again; it creates a new ntfy topic. | **uhmalert**. Si se instaló después de la copia, sus claves faltan en el `uhm.env` restaurado y no arranca. Ejecute `uhmalert.sh --install` otra vez; crea un tema de ntfy nuevo. |

### Config Reference (uhm.env)

| Variable | Description | Descripción |
|----------|--------------|-------------|
| `WAN_IFACE` | WAN interface owned by UHM, written by `uhmsetup.sh` into `uhm.env`. `uhmiptables.sh` reads it there and requires it to differ from the pydhcp LAN | Interfaz WAN propia de UHM, escrita por `uhmsetup.sh` en `uhm.env`. `uhmiptables.sh` la lee allí y exige que sea distinta de la LAN de pydhcp |
| `INTERFACESv4` | pydhcp's own value -- the LAN interface `pydhcpd` listens on, read from `/etc/pydhcp/pydhcp.env` at runtime; read by `fw/uhmiptables.sh` as its LAN interface, which also requires WAN to differ | Valor propio de pydhcp -- la interfaz LAN en la que escucha `pydhcpd`, leída desde `/etc/pydhcp/pydhcp.env` en cada ejecución; usada por `fw/uhmiptables.sh` como su interfaz LAN, que además exige una WAN distinta |
| `SERVER_IP` | This server's LAN IP, read from `/etc/pydhcp/pydhcp.env` at runtime. It is also the DHCP server address and is used by `uhmleases.sh` and `fw/uhmiptables.sh`. | Dirección IP de este equipo en la LAN, leída desde `/etc/pydhcp/pydhcp.env` en cada ejecución. También es la dirección del servidor DHCP y la usan `uhmleases.sh` y `fw/uhmiptables.sh`. |
| `UHM_INI_RANGE`, `UHM_END_RANGE` | First and last address of the fixed-IP range handed to voucher-authorized guests, as two complete IPv4 addresses -- same shape as pydhcp's own `SERV_INI_RANGE_BLOCK`/`SERV_END_RANGE_BLOCK`, so no netmask is assumed. Both endpoints must be usable host addresses under the configured subnet mask. | Primera y última dirección del rango de IP fijas que se entrega a los invitados autorizados por voucher, como dos direcciones IPv4 completas -- misma forma que el propio `SERV_INI_RANGE_BLOCK`/`SERV_END_RANGE_BLOCK` de pydhcp, así que no se asume ninguna máscara. Ambos extremos deben ser direcciones de host utilizables según la máscara configurada. |
| `UHM_ESSID` | Selected SSID, exactly as configured in UniFi | SSID seleccionado, tal como está configurado en UniFi |
| `UNIFI_HOTSPOT_ENABLED` | Required. `true` enables the portal and voucher flow, `false` enables direct DHCP blocking of unknown MACs. | Obligatoria. `true` habilita el flujo de portal y vouchers, `false` habilita el bloqueo DHCP directo de MAC desconocidas. |
| `UNIFI_CONTROLLER_URL` | e.g. `https://192.168.1.1:8443` | ej. `https://192.168.1.1:8443` |
| `UNIFI_USERNAME`, `UNIFI_PASSWORD` | Local UniFi admin | Admin local de UniFi |
| `UNIFI_SITE` | Internal UniFi site name. Setup selects a single site automatically. With several sites, Enter selects `default` if listed, otherwise the first site. If none are listed, setup warns and uses `default`. | Nombre interno del sitio UniFi. El instalador selecciona automáticamente el sitio si solo hay uno. Si hay varios, Enter elige `default` si aparece o el primero en caso contrario. Si no se lista ninguno, el instalador avisa y usa `default`. |
| `UNIFI_TYPE` | Either `unifi-os` or `classic` — sets the API path, login endpoint, session cookie name, and CSRF extraction method used by `uhmd.sh` | `unifi-os` o `classic` — define la ruta de la API, el endpoint de login, el nombre de la cookie de sesión y el método de extracción de CSRF que usa `uhmd.sh` |
| `UNIFI_CERT_PIN` | SHA-256 pin of the controller's TLS public key (format `sha256//<base64>`), computed by `uhmsetup.sh` at install time. Used by `uhmd.sh` with `curl --pinnedpubkey` to detect a swapped certificate; empty if `openssl` failed during setup, in which case the connection falls back to unpinned `-k` | Pin SHA-256 de la clave pública TLS del controlador (formato `sha256//<base64>`), calculado por `uhmsetup.sh` durante la instalación. Usado por `uhmd.sh` con `curl --pinnedpubkey` para detectar un certificado reemplazado; vacío si `openssl` falló durante la instalación, en cuyo caso la conexión cae a `-k` sin pin |
| `UHM_RELOAD` | Reload script. Installation sets `/etc/uhm/core/uhmreload.sh` without prompting. To use another executable script afterwards, edit this key manually in `uhm.env`. | Script de recarga. La instalación establece `/etc/uhm/core/uhmreload.sh` sin preguntar. Para utilizar después otro script ejecutable, modifique esta clave manualmente en `uhm.env`. |
| `UHM_LEASES` | Path to `uhmleases.sh`, invoked by `uhmreload.sh` as its first step (default `/etc/uhm/core/uhmleases.sh`) | Ruta a `uhmleases.sh`, invocado por `uhmreload.sh` como su primer paso (default `/etc/uhm/core/uhmleases.sh`) |
| `UHM_IPTABLES` | Path to the administrator's firewall script, invoked by `uhmreload.sh` as its second step (default `/etc/uhm/fw/uhmiptables.sh`) | Ruta al script de firewall del administrador, invocado por `uhmreload.sh` como su segundo paso (default `/etc/uhm/fw/uhmiptables.sh`) |
| `UHM_TOGGLES` | Path to the firewall switches, read by `uhmiptables.sh` and the FWView tab (default `/etc/uhm/fw/toggles.conf`) | Ruta a los interruptores del firewall, leída por `uhmiptables.sh` y la pestaña FWView (default `/etc/uhm/fw/toggles.conf`) |
| `UHM_LEASES_TIMEOUT_SECONDS` | Max seconds `uhmreload.sh` waits for `uhmleases.sh` before killing it (default `120`) | Segundos máximos que `uhmreload.sh` espera a `uhmleases.sh` antes de matarlo (default `120`) |
| `UHM_IPTABLES_TIMEOUT_SECONDS` | Max seconds `uhmreload.sh` waits for `uhmiptables.sh` before killing it (default `60`) | Segundos máximos que `uhmreload.sh` espera a `uhmiptables.sh` antes de matarlo (default `60`) |
| `SERV_MASK` | Network mask, read from `pydhcp.env` at runtime | Máscara de red, leída desde `pydhcp.env` en cada ejecución |
| `SERV_SUBNET` | Network address, read from `pydhcp.env` at runtime | Dirección de red, leída desde `pydhcp.env` en cada ejecución |
| `SERV_BROADCAST` | Broadcast address, read from `pydhcp.env` at runtime | Dirección de broadcast, leída desde `pydhcp.env` en cada ejecución |
| `SERV_DNS` | DNS servers for clients, read from `pydhcp.env` at runtime | Servidores DNS para clientes, leída desde `pydhcp.env` en cada ejecución |
| `SERV_DOMAIN` | Local domain from `pydhcp.env`, preserved by `uhmleases.sh` through DHCP option 15. Reload also synchronizes interface, access-control and local zone through core/pydns.py --configure | Dominio local de `pydhcp.env`, conservado por `uhmleases.sh` mediante la opción DHCP 15. La recarga sincroniza también interfaz, access-control y zona local mediante core/pydns.py --configure |
| `SERV_INI_RANGE_BLOCK`, `SERV_END_RANGE_BLOCK` | DHCP pool range for new/unknown clients, read from `pydhcp.env` at runtime | Rango del pool DHCP para clientes nuevos/desconocidos, leída desde `pydhcp.env` en cada ejecución |
| `ACL_PATH` | Base ACL directory, read from `pydhcp.env` at runtime | Directorio base de ACL, leída desde `pydhcp.env` en cada ejecución |
| `ACL_DHCP_PATH` | DHCP-related ACL files directory, read from `pydhcp.env` at runtime | Directorio de archivos ACL relacionados con DHCP, leída desde `pydhcp.env` en cada ejecución |
| `UHM_PATH` | UHM installation/data directory (default `/etc/uhm`) | Directorio de instalación/datos de UHM (default `/etc/uhm`) |
| `ACL_MAC_LIMITED` | List of limited device MAC addresses, read from `pydhcp.env` at runtime. Their web traffic goes through the proxy only with `SQUID=on` (see FWView) | Lista de direcciones MAC de dispositivos limitados, leída desde `pydhcp.env` en cada ejecución. Su tráfico web pasa por el proxy solo con `SQUID=on` (ver FWView) |
| `ACL_MAC_UNLIMITED` | Managed unrestricted MAC list, read from `pydhcp.env` at runtime | Lista de MAC gestionadas sin restricciones, leída desde `pydhcp.env` en cada ejecución |
| `UHM_MACAUTH` | Active hotspot-authorized MAC list -- UHM's own (default `/etc/uhm/acl/uhm-auth.txt`) | Lista de MAC autorizadas activas del hotspot -- propia de UHM (default `/etc/uhm/acl/uhm-auth.txt`) |
| `ACL_BLOCK_FILE` | Permanently blocked MAC list, read from `pydhcp.env` at runtime | Lista de MAC bloqueadas permanentemente, leída desde `pydhcp.env` en cada ejecución |
| `PYDHCPD_LEASES` | pydhcpd's own leases file path, read from `pydhcp.env` at runtime; read by `uhmd.sh`, `uhmleases.sh` and `uhmtool.sh` (default `/etc/pydhcp/core/pydhcpd.leases`) | Ruta del archivo de leases de pydhcpd, leída desde `pydhcp.env` en cada ejecución; usada por `uhmd.sh`, `uhmleases.sh` y `uhmtool.sh` (default `/etc/pydhcp/core/pydhcpd.leases`) |
| `UHM_GRACE` | Grace-period MAC list -- UHM's own (default `/etc/uhm/acl/uhm-grace.txt`) | Lista de MAC en período de gracia -- propia de UHM (default `/etc/uhm/acl/uhm-grace.txt`) |
| `UHM_QUEUE` | Path to the internal queue file that `uhmd.sh` prepares and `uhmleases.sh` processes to safely remove DHCP leases (default `/etc/uhm/acl/uhm-queue.txt`) | Ruta del archivo de cola que `uhmd.sh` prepara y `uhmleases.sh` procesa para retirar concesiones DHCP de forma segura (por defecto, `/etc/uhm/acl/uhm-queue.txt`) |
| `POLL_INTERVAL` | Wait after each complete daemon cycle, in seconds (default `20`) | Espera después de cada ciclo completo del daemon, en segundos (valor inicial `20`) |
| `RELOAD_SAFETY_INTERVAL_SECONDS` | Maximum interval between safety-net reloads (default `3600` seconds = 1 hour). It must be at least three times the sum of `UHM_LEASES_TIMEOUT_SECONDS` and `UHM_IPTABLES_TIMEOUT_SECONDS`, and never below `600` seconds; `uhmd` stops if either minimum is not met. | Intervalo máximo entre recargas preventivas (por defecto, `3600` segundos = 1 hora). Debe ser al menos tres veces la suma de `UHM_LEASES_TIMEOUT_SECONDS` y `UHM_IPTABLES_TIMEOUT_SECONDS`, y nunca inferior a `600` segundos; `uhmd` detiene el inicio si no se cumplen ambos mínimos. |
| `STARTUP_GRACE_SECONDS` | Grace window (seconds) for `uhmd.sh`'s initial UniFi login retry and its wait for `pydhcpd` to come up (default `120`). Also read by `serviceswatch.sh` to give its own functional login check (`uosserver.service`/`unifi.service`) the same exemption during this window; `uhmalert.sh` has its own separate key, `UHM_ALERT_QUIET_PERIOD_SECONDS` | Ventana de gracia (segundos) para el reintento inicial de login a UniFi de `uhmd.sh` y su espera a que `pydhcpd` arranque (default `120`). También la lee `serviceswatch.sh` para darle a su propio chequeo funcional de login (`uosserver.service`/`unifi.service`) la misma excepción durante esta ventana; `uhmalert.sh` tiene su propia clave separada, `UHM_ALERT_QUIET_PERIOD_SECONDS` |
| `UHM_ALERT_QUIET_PERIOD_SECONDS` | Grace window (seconds) for suppressing `uhmalert.sh` connectivity alerts right after `uhmd.service` starts (default `120`) | Ventana de gracia (segundos) para suprimir alertas de conectividad de `uhmalert.sh` justo después de que arranca `uhmd.service` (default `120`) |
| `CLEANUP_INTERVAL` | pydhcp's own value -- DHCP pool lease time in seconds, read from `pydhcp.env` at runtime (default `60`) | Valor propio de pydhcp -- tiempo de lease del pool DHCP en segundos, leída desde `pydhcp.env` en cada ejecución (default `60`) |
| `AUTHORIZED_LEASE_TIME` | pydhcp's own value -- DHCP lease time for authorized clients in seconds, read from `pydhcp.env` at runtime (default `2592000` = 30 days) | Valor propio de pydhcp -- tiempo de lease DHCP para clientes autorizados en segundos, leída desde `pydhcp.env` en cada ejecución (default `2592000` = 30 días) |
| `QUARANTINE_DURATION` | pydhcp's own value -- seconds an IP is held out of the pool after a DHCPDECLINE or `ping-check` conflict, read from `pydhcp.env` at runtime; written into `pydhcpd.conf` as `abandon-lease-time` (default `60`) | Valor propio de pydhcp -- segundos que una IP se aparta del pool tras un DHCPDECLINE o un conflicto de `ping-check`, leída desde `pydhcp.env` en cada ejecución; escrito en `pydhcpd.conf` como `abandon-lease-time` (default `60`) |
| `BLOCKDHCP_GRACE_SECONDS` | Time a new MAC can remain in grace without redeeming a voucher (default `86400` seconds = 24 hours). When the timer expires, `uhmleases.sh` adds it to `blockdhcp.txt` on the next reload, triggered by an ACL change or by the safety-net interval. | Tiempo que una MAC nueva puede permanecer en el período de gracia sin canjear un voucher (por defecto, `86400` segundos = 24 horas). Al agotarse, `uhmleases.sh` la añade a `blockdhcp.txt` durante la siguiente recarga, que puede activarse por un cambio en las ACL o por el intervalo preventivo. |
| `WPAD_ENABLED` | When `true`, `uhmleases.sh` probes the PAC URL before writing DHCP option 252. The probe requires a complete download with HTTP `200` | Cuando vale `true`, `uhmleases.sh` consulta la URL del PAC antes de escribir la opción DHCP 252. La comprobación exige una descarga completa con HTTP `200` |
| `WPAD_PORT` | pydhcp value: TCP port used by the Apache VirtualHost serving `wpad.pac` (default `18800`). The reference firewall rules also use this port to allow PAC access by ACL group. | Valor propio de pydhcp: puerto TCP del VirtualHost de Apache que sirve `wpad.pac` (por defecto, `18800`). Las reglas de firewall de referencia también usan este puerto para permitir el acceso al PAC según el grupo ACL. |
| `PING_CHECK_ENABLED` | pydhcp's own value -- `false` to disable pydhcpd ping-check before OFFER, set if ICMP is blocked, read from `pydhcp.env` at runtime (default `true`) | Valor propio de pydhcp -- `false` para deshabilitar el ping-check de pydhcpd antes del OFFER, usar si ICMP está bloqueado, leída desde `pydhcp.env` en cada ejecución (default `true`) |
| `PING_TIMEOUT_SECONDS` | pydhcp's own value -- seconds to wait for the ICMP reply before giving up and sending the OFFER, read from `pydhcp.env` at runtime; written into `pydhcpd.conf` as `ping-timeout` (default `1`) | Valor propio de pydhcp -- segundos a esperar la respuesta ICMP antes de desistir y enviar el OFFER, leída desde `pydhcp.env` en cada ejecución; escrito en `pydhcpd.conf` como `ping-timeout` (default `1`) |
| `UHM_NTFY_TOPIC` | ntfy.sh topic used by `uhmalert.sh` (optional component). Auto-generated by `uhmalert.sh --install`; absent if uhmalert is not installed | Topic de ntfy.sh que usa `uhmalert.sh` (componente opcional). Lo autogenera `uhmalert.sh --install`; ausente si uhmalert no está instalado |
| `UHM_API_FAIL_THRESHOLD` | Consecutive failing cycles `uhmalert.sh` requires before alerting (default `3`). Written by `uhmalert.sh --install` | Ciclos fallidos consecutivos que `uhmalert.sh` exige antes de alertar (default `3`). Lo escribe `uhmalert.sh --install` |
| `UHM_API_TIMEOUT_SECONDS` | Maximum duration of each UniFi API GET or POST request made by `uhmd.sh`, `uhmhotspot.sh` and `uhmtool.sh`. In `uhmd.sh` and `uhmhotspot.sh`, a request answered with HTTP `401` logs in again and is sent once more, with the same limit. Default: `30` seconds, written automatically by `uhmsetup.sh`. Also used by `uhmalert.sh` to calculate its log-silence interval. Must be a positive integer without leading zeros. Changing this default is not recommended. | Duración máxima de cada solicitud GET o POST de `uhmd.sh`, `uhmhotspot.sh` y `uhmtool.sh` a la API de UniFi. En `uhmd.sh` y `uhmhotspot.sh`, una solicitud que recibe HTTP `401` vuelve a iniciar sesión y se envía una vez más, con el mismo límite. Valor inicial: `30` segundos, escrito automáticamente por `uhmsetup.sh`. `uhmalert.sh` también lo utiliza para calcular el intervalo sin registros. Debe ser un entero positivo sin ceros iniciales. No se recomienda modificar este valor. |
| `UHM_ALERT_JITTER_SECONDS` | Additional tolerance for cycle delays before reporting a log gap. Default: `10` seconds. Written automatically by `uhmalert.sh --install`, without a prompt. Changing this default is not recommended. Accepts nonnegative integers without leading zeros. | Tolerancia adicional por retrasos entre ciclos antes de detectar una interrupción del registro. Valor inicial: `10` segundos. La escribe automáticamente `uhmalert.sh --install`, sin preguntas. No se recomienda modificar este valor. Acepta enteros no negativos sin ceros iniciales. |
| `UHM_ALERT_DEDUP_SECONDS` | Time during which an identical generic warning or error alert is suppressed. Default: `300` seconds. Written automatically by `uhmalert.sh --install`, without a prompt. Changing this default is not recommended. Accepts nonnegative integers without leading zeros. | Tiempo durante el cual se suprime una alerta genérica idéntica de advertencia o error. Valor inicial: `300` segundos. La escribe automáticamente `uhmalert.sh --install`, sin preguntas. No se recomienda modificar este valor. Acepta enteros no negativos sin ceros iniciales. |

> The values shown are installation defaults. Consumers validate their required keys and abort if those keys are missing or invalid.
>
> Los valores mostrados son valores iniciales de instalación. Los consumidores validan sus claves requeridas y abortan si faltan o son inválidas.

#### pydhcp.env example

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <strong>Example <code>/etc/pydhcp/pydhcp.env</code></strong> (written by pydhcp's own <code>pysetup.sh</code>). UHM reads these values from here at runtime and never copies them:
    </td>
    <td style="width: 50%; vertical-align: top;">
      <strong>Ejemplo de <code>/etc/pydhcp/pydhcp.env</code></strong> (lo escribe el propio <code>pysetup.sh</code> de pydhcp). UHM lee estos valores de aquí en cada ejecución y nunca los copia:
    </td>
  </tr>
</table>

```bash
# =============================================================================
# PYDHCP
# /etc/pydhcp/pydhcp.env
# =============================================================================

# Daemon
DHCPDv4_CONF=/etc/pydhcp/core/pydhcpd.conf
DHCPDv4_BIN=/usr/bin/python3
DHCPDv4_SCRIPT=/etc/pydhcp/core/pydhcpd.py
PYDHCPD_LEASES=/etc/pydhcp/core/pydhcpd.leases
INTERFACESv4=eth1
DAEMON_USER=pydhcpd
DAEMON_GROUP=pydhcpd

# Network
SERVER_IP=192.168.0.10
SERV_SUBNET=192.168.0.0
SERV_BROADCAST=192.168.0.255
SERV_MASK=255.255.255.0
SERV_INI_RANGE_BLOCK=192.168.0.230
SERV_END_RANGE_BLOCK=192.168.0.239
SERV_DNS=192.168.0.10
SERV_DOMAIN=home.arpa

# ACL
ACL_PATH=/etc/acl
ACL_MAC_LIMITED=/etc/acl/mac-limited.txt
ACL_MAC_UNLIMITED=/etc/acl/mac-unlimited.txt

# DHCP ACL
ACL_DHCP_PATH=/etc/pydhcp/acl
ACL_BLOCK_FILE=/etc/pydhcp/acl/blockdhcp.txt

# Leases
CLEANUP_INTERVAL=60
AUTHORIZED_LEASE_TIME=2592000
QUARANTINE_DURATION=60

# Features
WPAD_ENABLED=false
WPAD_PORT=18800
PING_CHECK_ENABLED=true
PING_TIMEOUT_SECONDS=1

# Performance
PING_CACHE_TTL_SECONDS=120
RATE_LIMIT_WINDOW_SECONDS=60
RATE_LIMIT_MAX=5
RESERVATION_TTL_SECONDS=30

# Backup
# Changing these defaults is not recommended
BACKUP_DIR=/etc/bak/pydhcp
# =============================================================================
```

#### uhm.env example

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmsetup.sh</code> writes <code>/etc/uhm/uhm.env</code> with UHM’s own keys. PyDHCP values remain in <code>pydhcp.env</code>. <code>uhmalert.sh --install</code> appends the last block.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmsetup.sh</code> escribe <code>/etc/uhm/uhm.env</code> con las claves propias de UHM. Los valores de PyDHCP permanecen en <code>pydhcp.env</code>. <code>uhmalert.sh --install</code> agrega el último bloque.
    </td>
  </tr>
</table>

```bash
# =============================================================================
# UHM
# /etc/uhm/uhm.env
# =============================================================================

# Network
WAN_IFACE=eth0

# UniFi
# Guest SSID
UHM_ESSID=EXAMPLE_SSID
UNIFI_HOTSPOT_ENABLED=true
# Unifi Access
UNIFI_CONTROLLER_URL=https://192.168.0.10:11443
UNIFI_USERNAME=admin
UNIFI_PASSWORD=mypass
# Internal site name selected during installation
UNIFI_SITE=default
# Unifi type (classic or unifi-os)
UNIFI_TYPE=unifi-os
# Cert
UNIFI_CERT_PIN=sha256//AbCdEfGhIjKlMnOpQrStUvWxYz0123456789ABCDE=

# Hotspot
# Hotspot Range
UHM_INI_RANGE=192.168.0.180
UHM_END_RANGE=192.168.0.220

# Daemon
POLL_INTERVAL=20
STARTUP_GRACE_SECONDS=120
RELOAD_SAFETY_INTERVAL_SECONDS=3600
BLOCKDHCP_GRACE_SECONDS=86400

# Scripts
UHM_RELOAD=/etc/uhm/core/uhmreload.sh
UHM_LEASES=/etc/uhm/core/uhmleases.sh
# Firewall, switches in toggles.conf
UHM_IPTABLES=/etc/uhm/fw/uhmiptables.sh
UHM_TOGGLES=/etc/uhm/fw/toggles.conf

# Timeouts
UHM_LEASES_TIMEOUT_SECONDS=120
UHM_IPTABLES_TIMEOUT_SECONDS=60

# API
# Changing these defaults is not recommended
UHM_API_TIMEOUT_SECONDS=30

# ACL
UHM_PATH=/etc/uhm
UHM_GRACE=/etc/uhm/acl/uhm-grace.txt
UHM_MACAUTH=/etc/uhm/acl/uhm-auth.txt
UHM_QUEUE=/etc/uhm/acl/uhm-queue.txt

# Backup
BACKUP_DIR=/etc/bak/uhm
# =============================================================================

# =============================================================================
# UHM ALERT
# =============================================================================
UHM_NTFY_TOPIC=uhm-alert-x7k2m9qv4p
UHM_API_FAIL_THRESHOLD=3
UHM_ALERT_QUIET_PERIOD_SECONDS=120
# Alert defaults
# Changing these defaults is not recommended
UHM_ALERT_JITTER_SECONDS=10
UHM_ALERT_DEDUP_SECONDS=300
# =============================================================================
```

#### Alert configuration

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmalert.sh --install</code> adds its alert settings to <code>uhm.env</code>. Reinstalling preserves the existing alert block.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmalert.sh --install</code> añade su configuración de alertas a <code>uhm.env</code>. Al reinstalar, conserva el bloque de alertas existente.
    </td>
  </tr>
</table>

#### Reconfigure

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Edit <code>/etc/uhm/uhm.env</code> for UHM credentials, SSID, hotspot range and timers. Edit <code>/etc/pydhcp/pydhcp.env</code> for network interfaces and DHCP settings. Edit <code>/etc/uhm/fw/toggles.conf</code>, or use the FWView tab, for the firewall switches.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Edite <code>/etc/uhm/uhm.env</code> para credenciales, SSID, rango hotspot y temporizadores de UHM. Edite <code>/etc/pydhcp/pydhcp.env</code> para interfaces de red y configuración DHCP. Edite <code>/etc/uhm/fw/toggles.conf</code>, o use la pestaña FWView, para los interruptores del firewall.
    </td>
  </tr>
</table>

```bash
# UHM credentials, SSID, hotspot range and timers
sudo nano /etc/uhm/uhm.env
# Network interfaces and DHCP settings
sudo nano /etc/pydhcp/pydhcp.env
# Firewall switches (or the FWView tab)
sudo nano /etc/uhm/fw/toggles.conf
```

### Daemon Cycle

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      The daemon waits <code>POLL_INTERVAL</code> seconds after each full cycle (default 20, configured in <code>uhm.env</code>). The time between cycle starts includes execution time plus this wait. Before the 11 cycle steps, the daemon recovers any interrupted expiry update. If recovery fails, it logs a warning and ends the cycle. Two additional tasks run within the cycle; see «Cycle Tasks» below. <ol> <li><strong>malformed</strong> — before any other step opens an ACL list, each list is checked against its own line format. <br> In <code>uhm-grace.txt</code>, <code>blockdhcp.txt</code> and the lease removal queue, a bad line is deleted and the cycle continues. Those lists authorize nothing. <br> In <code>uhm-auth.txt</code> a bad line is only reported with a <code>WARNING</code> and left in place. Deleting it would revoke a guest's access with no record beyond its disappearance, so it is left for <code>uhmleases.sh</code> to abort on. <br> <code>mac-*.txt</code> is never touched in this step.</li> <li><strong>vouchers</strong> — loads the full voucher list from UniFi (<code>stat/voucher</code>) into an in-memory cache shared by the sessions step.</li> <li><strong>snapshot</strong> — saves MD5 fingerprints of the ACL files before any modification. The <code>blockdhcp.txt</code> fingerprint is retained between cycles and refreshed on reload, so manual deletions also trigger a reload. The <code>uhm-auth.txt</code> fingerprint is retained too, so commenting out an entry triggers a reload on the next cycle. It is refreshed on reload, or when a complete reload started outside the daemon has already applied the current list. The fingerprints of <code>uhm-grace.txt</code> and the lease removal queue are taken before <strong>dedup</strong> for changes within the cycle.</li> <li><strong>dedup</strong> — consistency check between <code>uhm-auth.txt</code> and <code>blockdhcp.txt</code> only. It removes from <code>blockdhcp.txt</code> any MAC that also appears in <code>uhm-auth.txt</code>. It also repairs malformed lines of <code>blockdhcp.txt</code> when the MAC, the IP and the hostname can still be recovered, for example when the trailing <code>;</code> is missing. <br> A line that cannot be recovered, because a required field is empty after parsing, is discarded and an INFO is logged, instead of being written back malformed. Neither <code>blockdhcp.txt</code> nor <code>uhm-grace.txt</code> authorize anything, so discarding a broken entry only means that the MAC is treated as new again on its next lease. <br> This step never reads the content of <code>mac-*.txt</code>. See Managed MAC lists below.</li> <li><strong>sort</strong> — sorts and deduplicates <code>uhm-auth.txt</code> by IP.</li> <li><strong>expire</strong> — for each entry of <code>uhm-auth.txt</code> whose <code>END_TIME_EPOCH</code> is in the past, the step releases it: it queues a lease removal for <code>uhmleases.sh</code> and removes the entry from the file. <br> It applies whether the entry is active (<code>a;</code>) or deactivated (<code>#a;</code>). Unlike <code>mac-*.txt</code>, an entry of <code>uhm-auth.txt</code> is tied to a voucher's lifecycle and always has an expiry. Commenting it out does not pause that clock. See Client Lifecycle and Authentication for what happens on reconnect.</li> <li><strong>new leases</strong> — reads <code>pydhcpd.leases</code> directly. If a MAC is absent from <code>uhm-auth.txt</code>, <code>blockdhcp.txt</code>, <code>uhm-grace.txt</code>, and all <code>mac-*.txt</code> files, the daemon adds it to <code>uhm-grace.txt</code> with the time it was first seen. It checks the managed-device files directly. <br> No fixed IP of the hotspot range is assigned and no lease removal is queued. The client keeps its existing DHCP lease from the pool. <br> This is the step that makes new clients visible. Writing <code>uhm-grace.txt</code> is what triggers the reload step below.</li> <li><strong>sessions</strong> — queries <code>stat/guest</code> and filters by <code>end &gt; now</code>, because the <code>expired==false</code> flag is unreliable in UniFi, and by <code>authorized_by == &quot;voucher&quot;</code>. <br> That second filter is what keeps this list a voucher list. <code>stat/guest</code> reports every guest authorization whatever its origin, and UniFi records that origin on each session: <code>voucher</code> for a redeemed voucher, and <code>api</code> for an <code>authorize-guest</code> call to <code>cmd/stamgr</code>, made by this daemon's managed-MAC authorization, by the UniFi UI or by any external integration. <br> An <code>api</code> grant is backed by no voucher and expires on the duration that grant chose, so it must never be promoted. The flag is stored on the session itself, so it remains valid even after UniFi purges the voucher on quota exhaustion. <br> For each qualifying client that is not yet in <code>uhm-auth.txt</code>, this step assigns the next free IP of the hotspot range with hostname <code>guest{N}-{voucher_code}</code>. <br> Two cases are skipped: <ul> <li>Any MAC listed in <code>mac-*.txt</code>, active or commented, checked live against disk. This guards against a stale guest authorization, or one granted outside the daemon, for a managed device.</li> <li>A MAC revoked in an earlier cycle, while its <code>stat/guest</code> session is still the same one it had when it was revoked. Redeeming a voucher is the only way into <code>uhm-auth.txt</code>, and a session UniFi already invalidated must not reopen that door on its own.</li> </ul> </li> <li><strong>revoke</strong> — queries <code>stat/sta</code>. For each MAC of <code>uhm-auth.txt</code> that UniFi reports with <code>authorized=false</code>, it removes the entry from <code>uhm-auth.txt</code>, queues a lease removal and records the session's <code>end_time</code>, so that the sessions step above does not re-authorize it from that same session. <br> The record is dropped as soon as <code>stat/sta</code> stops reporting that MAC as <code>authorized=false</code>. Re-authorizing the client from the UniFi UI therefore takes effect on the next cycle. A genuinely new voucher carries a different <code>end_time</code> and is honoured immediately.</li> <li><strong>reload</strong> — compares the md5 of the ACLs against the baseline, including <code>uhm-grace.txt</code>, or takes a <code>mac-*.txt</code> change flagged by the independent watcher earlier in the same cycle. See Cycle Tasks. <br> If something changed, or if more than <code>RELOAD_SAFETY_INTERVAL_SECONDS</code> have passed since the last reload, one hour by default, it invokes <code>UHM_RELOAD</code> and waits for it to finish without a time limit of its own. <code>uhmreload.sh</code> bounds each of its own steps separately. See uhmreload. A single invocation covers both triggers when they coincide. <br> The safety-net path is what promotes expired grace entries to <code>blockdhcp.txt</code> on idle networks, where no new client would trigger a reload. <br> If nothing is due, nothing is logged. The daemon stays silent on cycles without changes, by design. See the LOGS section below.</li> <li><strong>kick</strong> — for each MAC newly promoted to <code>uhm-auth.txt</code> this cycle that's still connected (checked against <code>stat/sta</code>), force a disassociation via <code>kick-sta</code> so the client reconnects immediately with its new fixed IP instead of racing its stale pool lease. Also skips any <code>mac-*.txt</code> MAC, as defense-in-depth (structurally unreachable here, since step 8 already excludes them).</li> </ol>
    </td>
    <td style="width: 50%; vertical-align: top;">
      El daemon espera <code>POLL_INTERVAL</code> segundos después de cada ciclo completo (20 por defecto, configurado en <code>uhm.env</code>). Entre inicios transcurre la duración del ciclo más esta espera. Antes de los 11 pasos del ciclo, el daemon recupera cualquier actualización de vencimientos interrumpida. Si la recuperación falla, registra una advertencia y termina el ciclo. Además, dentro del ciclo operan dos tareas adicionales, que se explican en la sección «Cycle Tasks». <ol> <li><strong>malformed</strong> — Antes de procesar las listas ACL, el daemon comprueba que sus líneas respeten el formato correspondiente. <br> En <code>uhm-grace.txt</code>, <code>blockdhcp.txt</code> y la cola de concesiones, elimina las líneas inválidas y continúa, porque esas listas no conceden acceso. En <code>uhm-auth.txt</code>, registra una advertencia y conserva la línea para que <code>uhmleases.sh</code> detenga la recarga; eliminarla podría revocar el acceso sin dejar registro. Este paso no modifica los archivos <code>mac-*.txt</code>.</li> <li><strong>vouchers</strong> — carga la lista completa de vouchers desde UniFi (<code>stat/voucher</code>) en una caché en memoria compartida por el paso sessions.</li> <li><strong>snapshot</strong> — guarda huellas MD5 de los archivos ACL antes de cualquier modificación. La huella de <code>blockdhcp.txt</code> se conserva entre ciclos y se actualiza durante la recarga, para detectar también eliminaciones manuales. La huella de <code>uhm-auth.txt</code> también se conserva, por lo que comentar una entrada provoca una recarga en el ciclo siguiente. Se actualiza durante la recarga, o cuando una recarga completa iniciada fuera del daemon ya aplicó la lista actual. Las huellas de <code>uhm-grace.txt</code> y de la cola de concesiones se toman antes de <strong>dedup</strong> para detectar cambios dentro del ciclo.</li> <li><strong>dedup</strong> — compara <code>uhm-auth.txt</code> con <code>blockdhcp.txt</code> y elimina de la lista de bloqueo las MAC que ya están autorizadas. También repara las líneas de <code>blockdhcp.txt</code> cuando puede recuperar la MAC, la IP y el nombre del host, por ejemplo si falta el <code>;</code> final. <br> Una línea que no se puede recuperar, porque un campo obligatorio queda vacío tras el parseo, se descarta y se registra un INFO, en vez de reescribirse malformada. Ni <code>blockdhcp.txt</code> ni <code>uhm-grace.txt</code> autorizan nada, así que descartar una entrada rota solo significa que esa MAC vuelve a tratarse como nueva en su próximo lease. <br> Este paso nunca lee el contenido de <code>mac-*.txt</code>. Ver Listas de MAC gestionadas más abajo.</li> <li><strong>sort</strong> — ordena y deduplica <code>uhm-auth.txt</code> por IP.</li> <li><strong>expire</strong> — para cada entrada de <code>uhm-auth.txt</code> cuyo <code>END_TIME_EPOCH</code> ya pasó, el paso la libera: encola una remoción de lease para <code>uhmleases.sh</code> y elimina la entrada del archivo. <br> Aplica tanto si la entrada está activa (<code>a;</code>) como desactivada (<code>#a;</code>). A diferencia de <code>mac-*.txt</code>, una entrada de <code>uhm-auth.txt</code> está atada al ciclo de vida de un voucher y siempre tiene vencimiento. Comentarla no detiene ese reloj. Ver Client Lifecycle and Authentication para lo que ocurre al reconectarse.</li> <li><strong>clientes nuevos</strong> — lee directamente <code>pydhcpd.leases</code>. Si una MAC no aparece en <code>uhm-auth.txt</code>, <code>blockdhcp.txt</code>, <code>uhm-grace.txt</code> ni en los archivos <code>mac-*.txt</code>, el daemon la añade a <code>uhm-grace.txt</code> con la hora del primer contacto. Para comprobar los dispositivos gestionados, consulta directamente esos archivos. <br> No se asigna IP fija del rango del hotspot ni se encola remoción de lease. El cliente conserva la concesión DHCP del grupo de direcciones que ya tenía. <br> Este es el paso que hace visibles a los clientes nuevos. Escribir <code>uhm-grace.txt</code> es lo que dispara el paso de reload más abajo.</li> <li><strong>sessions</strong> — consulta <code>stat/guest</code> y filtra por <code>end &gt; now</code>, porque el flag <code>expired==false</code> no es confiable en UniFi, y por <code>authorized_by == &quot;voucher&quot;</code>. <br> Ese segundo filtro es lo que mantiene esta lista como lista de vouchers. <code>stat/guest</code> reporta toda autorización de invitado sea cual sea su origen, y UniFi registra ese origen en cada sesión: <code>voucher</code> para un voucher canjeado, y <code>api</code> para una llamada <code>authorize-guest</code> a <code>cmd/stamgr</code>, hecha por la autorización de MAC gestionadas de este daemon, por la UI de UniFi o por cualquier integración externa. <br> Una concesión <code>api</code> no está respaldada por ningún voucher y expira según la duración que eligiera esa concesión, así que nunca debe promoverse. El flag se guarda en la propia sesión, por lo que sigue siendo válido incluso después de que UniFi purgue el voucher al agotarse su cuota. <br> Para cada cliente que califique y no esté aún en <code>uhm-auth.txt</code>, este paso asigna la siguiente IP libre del rango del hotspot con hostname <code>guest{N}-{codigo_voucher}</code>. <br> Se omiten dos casos: <ul> <li>Cualquier MAC listada en <code>mac-*.txt</code>, activa o comentada, comprobada en vivo contra el disco. Esto protege frente a una autorización de invitado residual, o concedida fuera del daemon, para un dispositivo gestionado.</li> <li>Una MAC revocada en un ciclo anterior, mientras su sesión de <code>stat/guest</code> siga siendo la misma que tenía al ser revocada. Canjear un voucher es la única entrada a <code>uhm-auth.txt</code>, y una sesión que UniFi ya invalidó no debe reabrir esa puerta por su cuenta.</li> </ul> </li> <li><strong>revoke</strong> — consulta <code>stat/sta</code>. Para cada MAC de <code>uhm-auth.txt</code> que UniFi reporta con <code>authorized=false</code>, elimina la entrada de <code>uhm-auth.txt</code>, encola una remoción de lease y registra el <code>end_time</code> de la sesión, para que el paso sessions de arriba no la reautorice desde esa misma sesión. <br> El registro se descarta apenas <code>stat/sta</code> deja de reportar esa MAC como <code>authorized=false</code>. Por eso, reautorizar al cliente desde la UI de UniFi surte efecto en el ciclo siguiente. Un voucher realmente nuevo trae otro <code>end_time</code> y se respeta de inmediato.</li> <li><strong>reload</strong> — compara el md5 de las ACL contra la baseline, incluyendo <code>uhm-grace.txt</code>, o toma un cambio en <code>mac-*.txt</code> marcado por el watcher independiente antes, en el mismo ciclo. Ver Cycle Tasks. <br> Si algo cambió, o si pasó más de <code>RELOAD_SAFETY_INTERVAL_SECONDS</code> desde el último reload, una hora por defecto, invoca <code>UHM_RELOAD</code> y espera a que termine sin un límite de tiempo propio. <code>uhmreload.sh</code> acota cada uno de sus pasos por separado. Ver uhmreload. Una sola invocación cubre ambos disparadores cuando coinciden. <br> El camino de seguridad es el que promueve entradas de gracia expiradas a <code>blockdhcp.txt</code> en redes inactivas, donde ningún cliente nuevo dispararía un reload. <br> Si no hay nada pendiente, no se registra nada. El daemon permanece en silencio en los ciclos sin cambios, por diseño. Ver la sección LOGS más abajo.</li> <li><strong>kick</strong> — para cada MAC recién promovida a <code>uhm-auth.txt</code> en este ciclo que siga conectada (verificado contra <code>stat/sta</code>), fuerza una desasociación vía <code>kick-sta</code> para que el cliente se reconecte de inmediato con su nueva IP fija en vez de competir con su lease de pool ya vencido. También salta cualquier MAC de <code>mac-*.txt</code>, como defensa adicional (estructuralmente inalcanzable aquí, ya que el paso 8 ya las excluye).</li> </ol>
    </td>
  </tr>
</table>

### Cycle Tasks

| Aspect | Description | Descripción |
|---|---|---|
| Managed MAC change watcher | <ul><li>**mac-*.txt change watcher** (independent, not a numbered step): every cycle, right after **snapshot**, fingerprints all `mac-*.txt` files with a combined md5 (existence + content, no MAC/status parsing) and compares it to the previous cycle's. If it changed, it is flagged for the **reload** step of the same cycle, so a single `uhmreload.sh` invocation covers it together with any change of the ACL files above.</li><li>An edit produces two log messages in the same cycle because they mark separate events, not a duplicate: `2026-07-23 22:01:28 INFO: mac-*.txt changed, reload queued`<br> `2026-07-23 22:01:28 INFO: mac-*.txt changed, reloading now`<br> `2026-07-23 22:01:28 INFO: invoking /etc/uhm/core/uhmreload.sh`</li><li>The first line is the watcher noticing the change; the second is the reload step acting on it, immediately followed by the invocation. Seeing the first line without the second would itself be a sign something is wrong.</li></ul> | <ul><li>**Vigilante de cambios en mac-*.txt** (mecanismo independiente, no es un paso numerado): después de **snapshot**, compara la existencia y el contenido de esos archivos con el ciclo anterior mediante una huella MD5 combinada. No interpreta las MAC ni sus estados. Si detecta un cambio, lo marca para el paso **reload** del mismo ciclo; así una sola invocación de `uhmreload.sh` lo cubre junto con cualquier cambio de los archivos ACL anteriores.</li><li>Una edición produce dos mensajes de registro en el mismo ciclo, porque indican eventos distintos: `2026-07-23 22:01:28 INFO: mac-*.txt changed, reload queued`<br> `2026-07-23 22:01:28 INFO: mac-*.txt changed, reloading now`<br> `2026-07-23 22:01:28 INFO: invoking /etc/uhm/core/uhmreload.sh`</li><li>La primera línea indica que el vigilante detectó el cambio. La segunda muestra que el paso de recarga lo procesó; después aparece la invocación de `uhmreload.sh`. Si no aparece ese segundo mensaje, puede haber un problema.</li></ul> |
| Managed MAC authorization | <ul><li>This task runs immediately after **revoke** and reuses the `stat/sta` data already fetched for that cycle.</li><li>For each active MAC of `mac-*.txt` that `stat/sta` currently reports as `authorized=false`, it calls UniFi's `authorize-guest`. The duration is derived from `AUTHORIZED_LEASE_TIME / 60`, that is, the same lease time pydhcp already gives those devices, 30 days by default.</li><li>This exists because on a WLAN configured as Guest/Hotspot the AP keeps a client at the captive portal according to its own per-client `authorized` flag in UniFi. That happens regardless of the fixed-address DHCP bypass of `pydhcpd` and of the firewall rules of `uhmiptables.sh`. It was confirmed with direct queries to `stat/sta` showing `is_guest=true` and `authorized=false` for a `mac-*.txt` device with an otherwise correct fixed IP.</li><li>It only touches UniFi's own state, never `uhm-auth.txt` nor any local ACL. It is self-repairing by design: it keeps no separate "already authorized" cache, so it authorizes the device again on its own if the UniFi state ever decays.</li></ul> | <ul><li>Esta tarea se ejecuta justo después de **revoke** y reutiliza los datos de `stat/sta` que ya se obtuvieron en ese ciclo.</li><li>Para cada MAC activa de `mac-*.txt` que `stat/sta` reporta como `authorized=false`, llama a `authorize-guest` de UniFi. La duración se deriva de `AUTHORIZED_LEASE_TIME / 60`, es decir, el mismo lease time que pydhcp ya da a esos dispositivos, 30 días por defecto.</li><li>Esto existe porque en una WLAN configurada como Guest/Hotspot el AP mantiene al cliente en el portal cautivo según su propio flag `authorized` por cliente en UniFi. Ocurre con independencia del bypass DHCP de dirección fija de `pydhcpd` y de las reglas de firewall de `uhmiptables.sh`. Se confirmó con consultas directas a `stat/sta` que mostraban `is_guest=true` y `authorized=false` para un dispositivo de `mac-*.txt` con una IP fija por lo demás correcta.</li><li>Solo toca el estado propio de UniFi, nunca `uhm-auth.txt` ni ninguna ACL local. Es autorreparable por diseño: no mantiene una caché aparte de "ya autorizado", así que vuelve a autorizar el dispositivo por su cuenta si el estado de UniFi decae.</li></ul> |

### Client Lifecycle and Authentication

| Topic | Description | Descripción |
|---|---|---|
| Client lifecycle | **Hotspot enabled / Hotspot habilitado.**  A new client on the managed LAN receives a DHCP lease from <code>pydhcpd</code>'s pool. <br> <br> On the new-clients step, which runs on every <code>POLL_INTERVAL</code> cycle, <code>uhmd</code> reads <code>pydhcpd.leases</code> directly and writes the MAC into <code>uhm-grace.txt</code> along with a timestamp. That write is what triggers the reload. The reload runs <code>uhmleases.sh</code>, which performs the classification, the expiration and the blocking. <br> <br> From there, the MAC can follow two paths: <ul> <li>If the client enters a voucher, <code>uhmd</code> promotes it to <code>uhm-auth.txt</code> and assigns it a fixed IP from the hotspot range.</li> <li>If <code>BLOCKDHCP_GRACE_SECONDS</code> elapse without a voucher, the MAC moves to <code>blockdhcp.txt</code>. Reconnections during that period do not reset the timer.</li> </ul> When a voucher expires, the MAC is removed from <code>uhm-auth.txt</code>. It is not kept in any other location. On reconnecting it is treated as a new client and goes back to <code>uhm-grace.txt</code> with a fresh grace timer. <br> <br> <code>blockdhcp.txt</code> has two exits: removing the entry by hand, or adding the MAC to a <code>mac-*.txt</code> file. | Un cliente nuevo de la LAN administrada recibe un lease DHCP del pool de <code>pydhcpd</code>. <br> <br> En el paso de clientes nuevos, que se ejecuta en cada ciclo de <code>POLL_INTERVAL</code>, <code>uhmd</code> lee directamente <code>pydhcpd.leases</code> y escribe la MAC en <code>uhm-grace.txt</code> junto con una marca de tiempo. Esa escritura es la que dispara el reload. El reload ejecuta <code>uhmleases.sh</code>, que realiza la clasificación, la expiración y el bloqueo. <br> <br> A partir de ahí, la MAC puede seguir dos caminos: <ul> <li>Si el cliente introduce un voucher, <code>uhmd</code> la promueve a <code>uhm-auth.txt</code> y le asigna una IP fija del rango del hotspot.</li> <li>Si transcurre <code>BLOCKDHCP_GRACE_SECONDS</code> sin voucher, la MAC pasa a <code>blockdhcp.txt</code>. Las reconexiones durante ese periodo no reinician el contador.</li> </ul> Cuando un voucher expira, la MAC se elimina de <code>uhm-auth.txt</code>. No se conserva en ninguna otra ubicación. Al reconectarse se trata como un cliente nuevo y vuelve a <code>uhm-grace.txt</code> con un contador de gracia nuevo. <br> <br> <code>blockdhcp.txt</code> tiene dos salidas: eliminar la entrada manualmente, o incorporar la MAC a un archivo <code>mac-*.txt</code>. |
| Record format and deactivation | <code>a;MAC;IP;HOSTNAME;END_TIME_EPOCH;</code> in <code>uhm-auth.txt</code>. <br> <code>a;MAC;IP;HOSTNAME;FIRST_SEEN_EPOCH;</code> in <code>uhm-grace.txt</code>. <br> <br> The leading <code>a</code> means "active" and marks a well-formed entry. Any other leading character makes the line malformed. <br> <br> There is no opposite value. To deactivate an entry, comment out the whole line by adding <code>#</code> at the beginning. Do not edit the <code>a</code> itself. <br> <br> In <code>uhm-auth.txt</code>, commenting out a line only changes its treatment at the DHCP level: the client goes from a fixed address to the <code>blockdhcp</code> class, the same as a commented entry in <code>mac-*.txt</code>. <br> <br> Commenting out a line does not pause <code>END_TIME_EPOCH</code>. The expire step removes the line once the voucher's time is up, whether the line is active or commented. | <code>a;MAC;IP;HOSTNAME;END_TIME_EPOCH;</code> en <code>uhm-auth.txt</code>. <br> <code>a;MAC;IP;HOSTNAME;FIRST_SEEN_EPOCH;</code> en <code>uhm-grace.txt</code>. <br> <br> La <code>a</code> inicial significa "active" y marca una entrada bien formada. Cualquier otro carácter inicial hace que la línea esté malformada. <br> <br> No existe un valor opuesto. Para desactivar una entrada, comente la línea completa agregando <code>#</code> al inicio. No edite la <code>a</code>. <br> <br> En <code>uhm-auth.txt</code>, comentar una línea solo cambia su tratamiento a nivel DHCP: el cliente pasa de dirección fija a la clase <code>blockdhcp</code>, igual que una entrada comentada de <code>mac-*.txt</code>. <br> <br> Comentar una línea no detiene <code>END_TIME_EPOCH</code>. El paso expire elimina la línea una vez cumplido el tiempo del voucher, esté activa o comentada. |
| Malformed grace entries | <code>uhmleases.sh</code> discards, rather than keeps, any line with a bad status/MAC/epoch field. This is intentional: the only writer of this file always writes a valid entry, so a dropped MAC is simply re-added correctly on its next DHCP lease renewal — keeping a malformed line instead would block that self-repair, since the file's own MAC-match check would treat it as already tracked and never write a fresh, valid entry for it. | <code>uhmleases.sh</code> descarta, en vez de conservar, cualquier línea con status/MAC/epoch inválido. Es intencional: el único proceso que escribe este archivo siempre escribe una entrada válida, así que una MAC descartada simplemente se vuelve a agregar correctamente en su siguiente renovación de lease DHCP — conservar la línea malformada en cambio bloquearía esa autoreparación, porque el chequeo de coincidencia por MAC del archivo la trataría como ya rastreada y nunca escribiría una entrada nueva y válida para ella. |
| API authentication recovery | the CSRF token is extracted from the UniFi OS JWT payload (<code>csrfToken</code> field, <code>unifi-os</code>) or from the response header (<code>classic</code>) after login, and persisted to <code>/run/uhmd_session</code> so it survives across <code>$(...)</code> subshell boundaries. On HTTP 401 from any API call, the daemon re-authenticates once and retries automatically. | el token CSRF se extrae del payload JWT de UniFi OS (campo <code>csrfToken</code>, <code>unifi-os</code>) o del header de respuesta (<code>classic</code>) tras el login, y se persiste en <code>/run/uhmd_session</code> para que sobreviva el límite de subshells <code>$(...)</code>. Ante HTTP 401 de cualquier llamada API, el daemon re-autentica una vez y reintenta automáticamente. |
| UniFi UI reauthorization | After a client has been revoked, that is, after UniFi reported it as <code>authorized=false</code>, re-authorizing it from the UniFi UI takes one extra cycle to take effect. That is one <code>POLL_INTERVAL</code>, 20 seconds with the default value. <br> <br> This is not a delay in UniFi. It is the order of the daemon's own cycle. The sessions step (8) runs before <code>stat/sta</code> is queried for the revoke step (9). The record that blocks the re-authorization is therefore cleared only after sessions has already run, and the client is picked up on the following cycle. <br> <br> That order is deliberate. Querying <code>stat/sta</code> earlier would let a stale reading undo a voucher redeemed moments before. <br> <br> Redeeming a new voucher is not affected. It carries a different <code>end_time</code> and is honoured on the very next cycle. | Después de que un cliente ha sido revocado, es decir, después de que UniFi lo reportó como <code>authorized=false</code>, reautorizarlo desde la UI de UniFi tarda un ciclo extra en surtir efecto. Ese ciclo es un <code>POLL_INTERVAL</code>, 20 segundos con el valor por defecto. <br> <br> No es una demora de UniFi. Es el orden del propio ciclo del daemon. El paso sessions (8) se ejecuta antes de que se consulte <code>stat/sta</code> para el paso revoke (9). Por eso el registro que bloquea la reautorización solo se descarta cuando sessions ya se ejecutó, y el cliente se recoge en el ciclo siguiente. <br> <br> Ese orden es deliberado. Consultar <code>stat/sta</code> antes permitiría que una lectura obsoleta deshiciera un voucher canjeado instantes atrás. <br> <br> Canjear un voucher nuevo no se ve afectado. Trae otro <code>end_time</code> y se respeta en el ciclo inmediatamente siguiente. |

### ACL Management

#### ACL / data files — path ownership

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <ul><li><code>UHM</code> integrates <b>UniFi</b>, <code>pydhcp</code> and the administrator’s <code>iptables</code>/<code>ipset</code> configuration. Each component keeps its own ACLs and locations.</li><li><code>UHM</code> reads and writes the ACLs at those locations. Files belonging to other components keep their names and locations.</li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <ul><li><code>UHM</code> integra <b>UniFi</b>, <code>pydhcp</code> y la configuración de <code>iptables</code>/<code>ipset</code> del administrador. Cada componente conserva sus propias ACL y ubicaciones.</li><li><code>UHM</code> lee y escribe las ACL en esas ubicaciones. Los archivos de otros componentes conservan sus nombres y ubicaciones.</li></ul>
    </td>
  </tr>
</table>

```
/etc/uhm/acl/                # UHM's OWN data files (generated by this project;
                             # shipped as empty templates in the repo's acl/ folder,
                             # deployed once by uhmsetup.sh, never overwritten again)
├── uhm-auth.txt                  # voucher-authorized clients (fixed hotspot IP)
├── uhm-queue.txt                 # internal working file (uhmd.sh / uhmleases.sh only)
└── uhm-grace.txt                 # grace-period clients (no voucher yet)

/etc/acl/                # Administrator MAC lists
├── mac-limited.txt               # user-maintained; UHM only reads it
└── mac-unlimited.txt             # user-maintained; UHM only reads it

/etc/pydhcp/acl/               # pydhcp's own namespace -- NOT generated by UHM
└── blockdhcp.txt                 # permanently blocked MACs; owned by pydhcp,
                                  # reused (not owned) by uhmleases.sh
```

| Aspect | Description | Descripción |
|---|---|---|
| ACL ownership and paths | <ul><li>`UHM` works with ACLs belonging to three independent components: UHM, `pydhcp` and the administrator's `iptables`/`ipset` configuration.</li><li>The paths `ACL_PATH` (`/etc/acl`) and `ACL_DHCP_PATH` (`/etc/pydhcp/acl`), as well as the variables naming the files they contain, are configurable in `pydhcp.env`. This lets `UHM` respect the paths the administrator already uses for `pydhcp` and `iptables`, without imposing its own.</li><li>`uhm.env` is located directly in `/etc/uhm/`. It is not inside `/etc/uhm/acl/` because it is a configuration file, not a data list.</li><li>The only ACL path that belongs to UHM is: <br> `/etc/uhm/acl/`</li><li>That path is part of the installation and is kept or removed along with UHM, as applies during an update or an uninstall.</li></ul> | <ul><li>`UHM` trabaja con ACL pertenecientes a tres componentes independientes: UHM, `pydhcp` y la configuración de `iptables`/`ipset` del administrador.</li><li>Las rutas `ACL_PATH` (`/etc/acl`) y `ACL_DHCP_PATH` (`/etc/pydhcp/acl`), así como las variables que indican los archivos que contienen, son configurables en `pydhcp.env`. Esto permite que `UHM` respete las rutas que el administrador ya utiliza para `pydhcp` e `iptables`, sin imponer rutas propias.</li><li>`uhm.env` se encuentra directamente en `/etc/uhm/`. No está dentro de `/etc/uhm/acl/` porque es un archivo de configuración, no una lista de datos.</li><li>La única ruta de ACL que pertenece a UHM es: <br> `/etc/uhm/acl/`</li><li>Esta ruta forma parte de la instalación y se conserva o elimina junto con UHM, según corresponda durante una actualización o desinstalación.</li></ul> |
| Missing ACL creation | <ul><li>`uhmd.sh` and `uhmleases.sh` can create UHM's own three lists empty when they do not exist. Ownership of `blockdhcp.txt` and of the `mac-*.txt` files stays with the other components: UHM never decides their content.</li><li>Creating them empty is a different matter. A missing ACL list is never a reason to abort: `uhmd.sh`, `uhmleases.sh` and the `pydhcp` tools all create it empty, with mode 600 and owner `root`, so whichever runs first leaves the list in place for the others. An empty list is the correct starting state.</li></ul> | <ul><li>`uhmd.sh` y `uhmleases.sh` pueden crear vacías las tres listas propias de UHM cuando no existen. La propiedad de `blockdhcp.txt` y de los archivos `mac-*.txt` sigue siendo de los otros componentes: UHM nunca decide su contenido.</li><li>Crearlos vacíos es otra cosa. La ausencia de una lista ACL nunca es motivo de aborto: `uhmd.sh`, `uhmleases.sh` y las herramientas de `pydhcp` la crean vacía, con modo 600 y propietario `root`, así que el que corra primero deja la lista en su sitio para los demás. Una lista vacía es el estado inicial correcto.</li></ul> |

#### ACL priority order

| ACL | Priority Level | Description | Descripción |
|---|---|---|---|
| `mac-unlimited.txt` | 1 | List maintained by hand by the administrator. Designed for access points, switches, network printers, servers and any other communications equipment not subject to the captive portal or to firewall restrictions. Without it, UHM may treat them as guests and block them after the grace period, because they cannot redeem a voucher. Access points also need it so that their `dnsmasq` can resolve, through `SERVER_IP`, the DNS queries of guests on a captive portal SSID. A malformed line aborts with `ERROR`. | Lista mantenida manualmente por el administrador. Está diseñada para puntos de acceso, switches, impresoras en red, servidores y cualquier otro equipo de comunicaciones no sujeto al portal cautivo ni a restricciones del firewall. Sin ella, UHM puede tratarlos como invitados y bloquearlos al terminar el período de gracia, ya que no pueden canjear un voucher. Los puntos de acceso la necesitan además para que su `dnsmasq` resuelva, a través de `SERVER_IP`, las consultas DNS de los invitados de un SSID con portal cautivo. Una línea malformada aborta con `ERROR`. |
| `mac-limited.txt` | 2 | List maintained by hand by the administrator. Designed for equipment joining the local network. May be subject to firewall, proxy and other restrictions. A malformed line aborts with `ERROR`. | Lista mantenida manualmente por el administrador. Está diseñada para los equipos que se integran a una red local. Puede estar sujeta a restricciones de firewall, proxy, etc. Una línea malformada aborta con `ERROR`. |
| `uhm-auth.txt` | 3 | List operated by the `UHM` daemon. Designed for clients that entered with a valid UniFi voucher. May be subject to firewall, proxy and other restrictions. A malformed line aborts with `ERROR`. | Lista operada por el demonio `UHM`. Está diseñada para los clientes que ingresan con voucher válido de UniFi. Puede estar sujeta a restricciones de firewall, proxy, etc. Una línea malformada aborta con `ERROR`. |
| `uhm-grace.txt` | 0 | List operated by the `UHM` daemon. Designed for clients seen on the network that have not entered a voucher yet, during their grace period. Authorizes nothing on its own. A malformed line is dropped with `INFO` and the reload continues. | Lista operada por el demonio `UHM`. Está diseñada para los clientes vistos en la red que aún no ingresan un voucher, durante su período de gracia. No autoriza nada por sí sola. Una línea malformada se elimina con `INFO` y el reload continúa. |
| `blockdhcp.txt` | 0 | List managed by the `pydhcp` daemon and written by `uhmleases.sh`. It identifies clients that must not receive a DHCP lease. It grants no access by itself. A malformed line is logged and removed; the reload continues. | Lista gestionada por el demonio `pydhcp` y escrita por `uhmleases.sh`. Identifica a los clientes que no deben recibir una concesión DHCP. No concede acceso por sí sola. Si una línea no tiene el formato esperado, se registra y elimina; la recarga continúa. |
| `uhm-queue.txt` | 0 | Internal list used by the `UHM` daemon to hold MAC addresses whose DHCP leases must be removed during the next reload. The list is cleared after processing. It grants no access. A malformed line is logged and removed; the reload continues. | Lista interna que usa el daemon de `UHM` para guardar las direcciones MAC cuyas concesiones DHCP deben retirarse en la próxima recarga. Se vacía después de procesarlas. No concede acceso. Si una línea no tiene el formato esperado, se registra y elimina; la recarga continúa. |

> **Note:** To promote a client from a lower-priority list to an administrator-managed `mac-*.txt` list, **copy and paste; do not cut and paste**. Save the destination first and leave the source entry in place. For example, copy a client from `blockdhcp.txt` to `mac-limited.txt`. Use the destination format and assign an IP outside the reserved hotspot and DHCP pool ranges. On reload, `uhmleases.sh` keeps the higher-priority entry and removes the active entry with the same MAC from the lower-priority list. This avoids leaving the client in neither list between two saves. This recommendation does not apply to transfers between two `mac-*.txt` files: duplicates between those files abort the reload.
>
> **Nota:** Para promover un cliente desde una lista de menor prioridad a una lista `mac-*.txt` administrada manualmente, **copia y pega; no cortes y pegues**. Guarda primero el destino y conserva la entrada de origen. Por ejemplo, copia un cliente de `blockdhcp.txt` a `mac-limited.txt`. Utiliza el formato del destino y asigna una IP fuera de los rangos reservados del hotspot y del pool DHCP. Durante la recarga, `uhmleases.sh` conserva la entrada de mayor prioridad y elimina la entrada activa con la misma MAC de la lista inferior. Esto evita que el cliente quede sin entrada en ambas listas entre dos guardados. Esta recomendación no se aplica a traslados entre dos archivos `mac-*.txt`: los duplicados entre esos archivos detienen la recarga.

> Lines starting with `#` are treated as deactivated and get blocked. Only applies to the ACLs with Priority Level 1, 2 and 3.
>
> Las líneas que comienzan con `#` se consideran desactivadas y serán bloqueadas. Solo aplica a las ACL con Priority Level 1, 2 y 3.

### Core

| Description | Descripción |
|---|---|
| <code>core/</code> holds the reload mechanism itself. See Scope. <code>uhmd.sh</code> and <code>uhmd.service</code> run the daemon. Whenever an ACL changes, the daemon calls <code>uhmreload.sh</code>, which runs <code>uhmleases.sh</code> to synchronize the ACLs and DHCP leases. | <code>core/</code> contiene los componentes principales de UHM. Consulta la sección Scope. <code>uhmd.sh</code> y <code>uhmd.service</code> ejecutan el daemon. Cuando cambia una ACL, el daemon llama a <code>uhmreload.sh</code>, que ejecuta <code>uhmleases.sh</code> para sincronizar las ACL y las concesiones DHCP. |
| <code>tools/</code>, the next section, holds the required shared reader <code>uhmenv.sh</code> and independent utilities. <code>fw/uhmiptables.sh</code> is needed to enforce the firewall, but its absence does not prevent <code>uhmd</code> from starting or from classifying clients correctly. See <em>Reload failure and backoff</em> below. | <code>tools/</code>, la sección siguiente, contiene el lector compartido obligatorio <code>uhmenv.sh</code> y utilidades independientes. <code>fw/uhmiptables.sh</code> es necesario para aplicar el firewall, pero su ausencia no impide que <code>uhmd</code> arranque ni que clasifique clientes correctamente. Ver <em>Reload failure and backoff</em> más abajo. |

#### uhmd

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmd.sh</code> is UHM's main background service. It queries the UniFi controller and coordinates ACL updates during each cycle, then waits <code>POLL_INTERVAL</code> seconds (20 by default). See Daemon Cycle above for the full 11-step breakdown.
      <br><br>
      Installed at <code>/etc/uhm/core/uhmd.sh</code>.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmd.sh</code> es el proceso principal de UHM y se ejecuta como servicio en segundo plano. Consulta el controlador UniFi y coordina la actualización de las ACL durante cada ciclo; después espera <code>POLL_INTERVAL</code> segundos (20 por defecto). Ver Daemon Cycle arriba para el detalle completo de los 11 pasos.
      <br><br>
      Instalado en <code>/etc/uhm/core/uhmd.sh</code>.
    </td>
  </tr>
</table>

##### Startup sequence (server or controller reboot)

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>After a server reboot, the login endpoint may respond before UniFi's data APIs (<code>stat/voucher</code>, <code>stat/guest</code>, and <code>stat/sta</code>) are ready. A successful login therefore does <b>not</b> mean the controller is fully operational; the log records both events separately:</li><li>This example uses LogView columns: timestamp, level and message, oldest first. <code>&lt;DATE&gt;</code>, interface names and counters are placeholders; times illustrate the order. The first <code>uhmd done</code> belongs to the previous daemon instance. The watchdog and alert monitor may interleave their messages during startup.</li><li>Both parts are expected and self-resolving. The login retries are <code>uhmd.sh</code> waiting out <code>STARTUP_GRACE_SECONDS</code> while UniFi OS itself is still coming up. The couple of data-endpoint failures right after a successful login happen because UniFi OS brings its auth endpoint up slightly before the rest of its API is ready to serve — a few seconds of lag, not a real failure. <code>UniFi backend ready</code> logs exactly once, on the transition from any of <code>stat/voucher</code>/<code>stat/guest</code>/<code>stat/sta</code> failing to all three succeeding together — the single line to watch for "the daemon is now fully operational" instead of inferring it from the absence of further warnings.</li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>Después de reiniciar el servidor, el inicio de sesión puede responder antes de que las API de datos de UniFi (<code>stat/voucher</code>, <code>stat/guest</code> y <code>stat/sta</code>) estén listas. Por eso, iniciar sesión correctamente <b>no</b> significa que el controlador ya esté completamente operativo; el registro muestra ambos momentos por separado:</li><li>El ejemplo usa las columnas de LogView: fecha y hora, nivel y mensaje, del más antiguo al más reciente. <code>&lt;DATE&gt;</code>, las interfaces y los contadores son placeholders; las horas ilustran el orden. El primer <code>uhmd done</code> corresponde a la instancia anterior del demonio. El supervisor y el monitor de alertas pueden intercalar mensajes durante el arranque.</li><li>Ambas situaciones son temporales y suelen resolverse por sí solas. Los reintentos de inicio de sesión ocurren mientras <code>uhmd.sh</code> espera a que termine <code>STARTUP_GRACE_SECONDS</code> y UniFi OS completa su arranque. Los fallos de las API de datos justo después de iniciar sesión ocurren porque UniFi OS habilita el servicio de autenticación antes que el resto de la API. Suelen durar unos segundos. <code>UniFi backend ready</code> se registra exactamente una vez, en la transición de cualquiera de <code>stat/voucher</code>/<code>stat/guest</code>/<code>stat/sta</code> fallando a los tres respondiendo juntos — la línea que confirma que el daemon ya está completamente operativo; no hace falta inferirlo por la ausencia de advertencias.</li></ul>
    </td>
  </tr>
</table>

```text
<DATE> 08:00:00	INFO	uhmd done
<DATE> 08:02:00	INFO	Installation verified
<DATE> 08:02:00	INFO	uhmd start...
<DATE> 08:02:00	INFO	interface: <IFACE_1>=UP
<DATE> 08:02:00	INFO	interface: <IFACE_2>=UP
<DATE> 08:02:00	INFO	interface: <IFACE_3>=UP
<DATE> 08:02:00	INFO	interface: <IFACE_4>=DOWN
<DATE> 08:02:00	INFO	interface: <IFACE_5>=UP
<DATE> 08:02:00	INFO	UniFi login failed (HTTP 000), retry in grace
<DATE> 08:02:10	INFO	UniFi login failed (HTTP 000), retry in grace
<DATE> 08:02:20	INFO	UniFi login failed (HTTP 000), retry in grace
<DATE> 08:02:30	INFO	UniFi login OK
<DATE> 08:02:30	INFO	Could not load vouchers (rc=empty) -skip
<DATE> 08:02:40	INFO	Could not load vouchers (rc=empty) -skip
<DATE> 08:02:50	INFO	Could not load vouchers (rc=empty) -skip
<DATE> 08:02:50	INFO	<FAILURE_COUNT> failures within startup grace -skip
<DATE> 08:03:00	INFO	Could not load vouchers (rc=empty) -skip
<DATE> 08:03:10	INFO	startup, invoking uhmreload
<DATE> 08:03:10	INFO	uhmreload start...
<DATE> 08:03:10	INFO	uhmleases start...
<DATE> 08:03:19	INFO	blockdhcp=112|limited=99|unlimited=35|hotspot=18|grace=14
<DATE> 08:03:19	INFO	uhmleases done
<DATE> 08:03:20	INFO	uhmiptables start...
<DATE> 08:03:30	INFO	uhmiptables done
<DATE> 08:03:30	INFO	uhmreload done
```

##### Managed MAC lists are optional

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <code>mac-*.txt</code> files are entirely optional. <code>uhmsetup.sh</code> only creates the empty <code>/etc/acl</code> directory; it never creates any <code>mac-*.txt</code> file itself. <code>uhmleases.sh</code> does create <code>mac-limited.txt</code> and <code>mac-unlimited.txt</code> (empty) on its first run if they're missing, and leaving both files empty is a fully supported configuration: with no managed MACs, new clients follow the configured mode: grace with Hotspot or direct blocking without Hotspot. Nothing in <code>uhmd.sh</code> or <code>uhmleases.sh</code> requires a non-empty <code>mac-*.txt</code> to function — every place that reads them (a glob with <code>nullglob</code>, or a fixed path already guaranteed to exist) degrades cleanly to "nothing is managed" when they're empty or absent.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Los archivos <code>mac-*.txt</code> son totalmente opcionales. <code>uhmsetup.sh</code> solo crea el directorio vacío <code>/etc/acl</code>; nunca crea ningún archivo <code>mac-*.txt</code> por sí mismo. <code>uhmleases.sh</code> sí crea <code>mac-limited.txt</code> y <code>mac-unlimited.txt</code> (vacíos) en su primera ejecución si faltan, pero dejar ambos archivos vacíos es una configuración admitida: sin MAC gestionadas, los clientes nuevos siguen el modo configurado: gracia con Hotspot o bloqueo directo sin Hotspot. UHM funciona aunque esos archivos estén vacíos o no existan: en ese caso, trata todos los clientes como no gestionados.
    </td>
  </tr>
</table>

##### Managed MAC list edits (mac-*.txt)

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>The independent watcher in Daemon Cycle detects edits to any <code>mac-*.txt</code> file by comparing a combined MD5 fingerprint of the whole set across cycles. It does not determine which MAC or field changed. It marks the change and the reload runs in the <b>same</b> cycle.</li><li>Whatever the edit actually was (block/reactivate/add/remove/IP change), <code>uhmleases.sh</code> is what interprets it on that reload: an active (<code>a;</code>) line gets a fixed-address DHCP entry; a commented (<code>#a;</code>) line joins the same <code>blockdhcp</code> deny class as <code>blockdhcp.txt</code>, so <code>pydhcpd</code> denies it a lease outright.</li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>El supervisor independiente descrito en Daemon Cycle detecta cambios en cualquier archivo <code>mac-*.txt</code> comparando una huella MD5 combinada del conjunto entre ciclos. No identifica qué MAC o campo cambió. Marca el cambio y la recarga se ejecuta en el <b>mismo</b> ciclo.</li><li>Sea cual sea la edición real (bloqueo/reactivación/alta/baja/cambio de IP), <code>uhmleases.sh</code> es quien la interpreta en ese reload: una línea activa (<code>a;</code>) recibe una entrada DHCP de dirección fija; una línea comentada (<code>#a;</code>) entra en la misma clase de denegación <code>blockdhcp</code> que <code>blockdhcp.txt</code>, así que <code>pydhcpd</code> le niega el lease directamente.</li></ul>
    </td>
  </tr>
</table>

```text
2026-07-23 14:13:45 INFO: mac-*.txt changed, reload queued
2026-07-23 14:13:45 INFO: mac-*.txt changed, reloading now
2026-07-23 14:13:45 INFO: invoking /etc/uhm/core/uhmreload.sh
```

#### uhmd.service

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>Systemd unit for <code>uhmd.sh</code>. <code>Restart=always</code> with <code>RestartSec=10</code> restarts the daemon on any crash; <code>StartLimitIntervalSec=300</code> / <code>StartLimitBurst=10</code> (in <code>[Unit]</code>) cap it at 10 restarts per 5 minutes before systemd marks it <code>start-limit-hit</code> and stops trying — a general crash-loop guard, not specific to any one failure mode. <code>After=network.target pydhcpd.service</code> / <code>Wants=pydhcpd.service</code> order startup after the DHCP backend, though <code>uhmd.sh</code> still tolerates <code>pydhcpd</code> coming up late via its own startup grace (see Daemon Cycle).</li><li>Installed at <code>/etc/systemd/system/uhmd.service</code>, deployed from the repo's <code>config/service/uhmd.service</code>.</li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>Unit systemd para <code>uhmd.sh</code>. <code>Restart=always</code> con <code>RestartSec=10</code> reinicia el daemon ante cualquier caída; <code>StartLimitIntervalSec=300</code> / <code>StartLimitBurst=10</code> (en <code>[Unit]</code>) lo limitan a 10 reinicios cada 5 minutos antes de que systemd lo marque <code>start-limit-hit</code> y deje de intentarlo — una protección general contra crash-loops, no específica de un solo modo de fallo. <code>After=network.target pydhcpd.service</code> / <code>Wants=pydhcpd.service</code> ordenan el arranque después del servidor DHCP, aunque <code>uhmd.sh</code> igual tolera que <code>pydhcpd</code> arranque tarde gracias a su propio período de gracia al inicio (ver Daemon Cycle).</li><li>Instalado en <code>/etc/systemd/system/uhmd.service</code>, desplegado desde <code>config/service/uhmd.service</code> del repositorio.</li></ul>
    </td>
  </tr>
</table>

##### Sandboxing

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Sandboxing limits the resources a process can access and the operations it can perform. In UHM, systemd applies these restrictions to <code>uhmd.service</code> to limit the impact of failures or intrusions.<br><br>
      <code>PrivateTmp=yes</code>, <code>ProtectHome=read-only</code>, <code>ProtectControlGroups=yes</code>, <code>ProtectClock=yes</code>, <code>ProtectHostname=yes</code>, <code>ProtectKernelLogs=yes</code>, <code>LockPersonality=yes</code>, <code>RestrictRealtime=yes</code> and <code>RestrictSUIDSGID=yes</code> are applied — none of them intersect any path or syscall this daemon or its reload chain actually uses (<code>PrivateTmp</code> gives <code>uhmreload.sh</code>'s trace files and <code>uhmleases.sh</code>'s <code>mktemp</code> calls an isolated <code>/tmp</code>, with no downside since nothing outside the reload chain needs to see them). One more common hardening directive is intentionally <b>not</b> set, because it would break real functionality: <code>ProtectSystem=strict</code> would make <code>/etc</code> read-only, but <code>uhmleases.sh</code> rewrites <code>/etc/pydhcp/core/pydhcpd.conf</code> and <code>pydhcpd.leases</code> on every reload, and the admin-supplied <code>uhmiptables.sh</code> is arbitrary code that may need to write anywhere on the system (persistent ipset/iptables rule files, etc.) — a static <code>ReadWritePaths</code> allowlist can't be correct in general for a script the admin fully controls.
    </td>
    <td style="width: 50%; vertical-align: top;">
      El aislamiento de procesos (sandboxing) limita los recursos accesibles y las operaciones permitidas. En UHM, systemd aplica estas restricciones a <code>uhmd.service</code> para limitar el impacto de fallos o intrusiones.<br><br>
      Se aplican <code>PrivateTmp=yes</code>, <code>ProtectHome=read-only</code>, <code>ProtectControlGroups=yes</code>, <code>ProtectClock=yes</code>, <code>ProtectHostname=yes</code>, <code>ProtectKernelLogs=yes</code>, <code>LockPersonality=yes</code>, <code>RestrictRealtime=yes</code> y <code>RestrictSUIDSGID=yes</code> — ninguna interseca con ninguna ruta o syscall que el daemon o su cadena de reload usen realmente (<code>PrivateTmp</code> le da a los trace files de <code>uhmreload.sh</code> y a los <code>mktemp</code> de <code>uhmleases.sh</code> un <code>/tmp</code> aislado, sin ninguna desventaja ya que nada fuera de la cadena de reload necesita verlos). Una directiva de hardening común se deja intencionalmente <b>fuera</b>, porque rompería funcionalidad real: <code>ProtectSystem=strict</code> dejaría <code>/etc</code> de solo lectura, pero <code>uhmleases.sh</code> reescribe <code>/etc/pydhcp/core/pydhcpd.conf</code> y <code>pydhcpd.leases</code> en cada reload, y el <code>uhmiptables.sh</code> que provee el administrador es código arbitrario que puede necesitar escribir en cualquier parte del sistema (archivos de persistencia de ipset/iptables, etc.) — una whitelist estática de <code>ReadWritePaths</code> no puede ser correcta en general para un script que el administrador controla por completo.
    </td>
  </tr>
</table>

#### uhmreload

| Aspect | Description | Descripción |
|---|---|---|
| Reload sequence | <ul><li>`uhmreload.sh` synchronizes the DHCP leases and firewall rules after an ACL change. `uhmd` also runs it periodically according to `RELOAD_SAFETY_INTERVAL_SECONDS` (one hour by default), even when no ACL has changed. This lets UHM promote expired grace entries and rebuild the firewall on idle networks. You can run the script manually for troubleshooting, but only while `uhmd.service` is active. It runs `uhmleases.sh` first and then `uhmiptables.sh`; the two scripts handle failures differently, as described below.</li><li>Installed at `/etc/uhm/core/uhmreload.sh`.</li></ul> | <ul><li>`uhmreload.sh` sincroniza las concesiones DHCP y las reglas del firewall después de un cambio en las ACL. `uhmd` también lo ejecuta periódicamente según `RELOAD_SAFETY_INTERVAL_SECONDS` (una hora por defecto), aunque las ACL no hayan cambiado. Así, UHM puede pasar a bloqueo las entradas de gracia vencidas y reconstruir el firewall en redes sin actividad. Puedes ejecutar el script manualmente para diagnosticar problemas, pero solo mientras `uhmd.service` esté activo. Primero ejecuta `uhmleases.sh` y luego `uhmiptables.sh`; cada script gestiona los errores de forma distinta, como se explica abajo.</li><li>Instalado en `/etc/uhm/core/uhmreload.sh`.</li></ul> |

##### Reload triggers

Two separate triggers invoke `uhmreload.sh`, each logged differently so the reason is clear from the log alone: / Dos disparadores distintos invocan `uhmreload.sh`, cada uno con un log diferente para que la razón sea clara solo con leerlo:

| Trigger | Log line | Description | Descripción |
|--------|-----------|--------------|---------------|
| Cycle | `2026-07-23 22:01:31 INFO: invoking /etc/uhm/core/uhmreload.sh` | The normal case: an ACL file actually changed (or `RELOAD_SAFETY_INTERVAL_SECONDS` elapsed), detected by `uhmd.sh` every `POLL_INTERVAL` | El caso normal: una ACL realmente cambió (o venció `RELOAD_SAFETY_INTERVAL_SECONDS`), detectado por `uhmd.sh` en cada `POLL_INTERVAL` |
| Startup | `2026-08-11 07:53:05 INFO: startup, invoking uhmreload` | On every `uhmd.sh` start, regardless of ACL state: iptables/ipset rules don't survive a reboot even if the ACL files themselves didn't change, so this one does not wait for a diff. With Hotspot enabled it runs after the UniFi login: if the login fails, `uhmd` removes expired vouchers and reloads before exiting, only if no load has succeeded since boot or `uhm-auth.txt` changed since the recorded load | En cada inicio de `uhmd.sh`, sin importar el estado de las ACLs: las reglas de iptables/ipset no sobreviven un reboot aunque los archivos ACL no hayan cambiado, así que esta no espera un diff. Con Hotspot habilitado se ejecuta después del login en UniFi: si el login falla, `uhmd` retira los vouchers vencidos y recarga antes de terminar, solo si no hubo una carga correcta desde el arranque del servidor o si `uhm-auth.txt` cambió desde la carga registrada |

##### Per-step timeouts

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmd.sh</code> waits for <code>uhmreload.sh</code> with no time limit of its own. <code>uhmreload.sh</code> bounds each step individually instead: <code>UHM_LEASES_TIMEOUT_SECONDS</code> (default 120) and <code>UHM_IPTABLES_TIMEOUT_SECONDS</code> (default 60), both adjustable in <code>uhm.env</code>. A step that exceeds its limit is killed, its trace saved to <code>/var/log/&lt;step&gt;-failure.trace</code>, and the reload aborts the same way as any other failure. This is a single fixed-name file per step (<code>uhmleases-failure.trace</code>, <code>uhmiptables-failure.trace</code>), overwritten on every new failure of that step -- not one file per attempt, so it never accumulates. A successful run leaves the previous trace (if any) untouched; the file only reflects the most recent failure.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <code>uhmd.sh</code> espera a <code>uhmreload.sh</code> sin ningún límite de tiempo propio. <code>uhmreload.sh</code> acota cada paso por separado: <code>UHM_LEASES_TIMEOUT_SECONDS</code> (default 120) y <code>UHM_IPTABLES_TIMEOUT_SECONDS</code> (default 60), ambos ajustables en <code>uhm.env</code>. Un paso que excede su límite se mata, su trace se guarda en <code>/var/log/&lt;paso&gt;-failure.trace</code>, y el reload aborta igual que cualquier otro fallo. Es un único archivo de nombre fijo por paso (<code>uhmleases-failure.trace</code>, <code>uhmiptables-failure.trace</code>), sobrescrito en cada nueva falla de ese paso — no un archivo por intento, así que nunca se acumula. Una corrida exitosa deja el trace anterior (si existe) intacto; el archivo solo refleja la falla más reciente.
    </td>
  </tr>
</table>

#### uhmleases

| Aspect | Description | Descripción |
|---|---|---|
| Hotspot integration | **Hotspot enabled / Hotspot habilitado.**  **uhmleases.sh** manages the DHCP leases and ACLs of [pydhcp](https://github.com/maravento/pydhcp), with UniFi Hotspot integration: it reads `/etc/uhm/acl/uhm-auth.txt` and `/etc/uhm/acl/uhm-grace.txt` as authoritative classification lists during lease processing, applies a grace period for unseen MACs (`BLOCKDHCP_GRACE_SECONDS`, default 24h), and synchronizes hotspot-related ACL entries. | **uhmleases.sh** gestiona los leases DHCP y las ACL de [pydhcp](https://github.com/maravento/pydhcp), con integración de UniFi Hotspot: lee `/etc/uhm/acl/uhm-auth.txt` y `/etc/uhm/acl/uhm-grace.txt` como listas autoritativas de clasificación durante el procesamiento de leases, aplica un período de gracia para MACs nuevas (`BLOCKDHCP_GRACE_SECONDS`, default 24h), y sincroniza entradas ACL relacionadas con el hotspot. |
| Configuration sources | The script runs from `/etc/uhm/core/uhmleases.sh` and requires `/etc/pydhcp`. It reads `/etc/pydhcp/pydhcp.env` first and `/etc/uhm/uhm.env` afterwards. Network and DHCP keys belong to the former; hotspot keys belong to the latter. Edit each key in its owning file. | El script se ejecuta desde `/etc/uhm/core/uhmleases.sh` y requiere `/etc/pydhcp`. Lee primero `/etc/pydhcp/pydhcp.env` y después `/etc/uhm/uhm.env`. Las claves de red y DHCP pertenecen al primero; las claves del hotspot, al segundo. Edite cada clave en su archivo propietario. |
| Execution locks | **Two locks, two purposes.** `/var/lock/uhmleases.lock` only prevents a second copy of this same script: if it is already taken, the run logs `INFO: another uhmleases execution is in progress -skip` and exits 75. `/var/lock/uhmd-cycle.lock` is the mechanism lock, shared with `uhmd.sh` and with the panel's ACL save. It is acquired unconditionally, whoever invoked the script — the daemon cycle, `uhmreload.sh`, or a manual run — because the guard belongs to the script that writes, not to its caller. The wait is bounded to 10 seconds; if the lock is still held, the run logs `INFO: uhmd-cycle.lock busy -skip` and exits 75, with no changes. Once taken, it is held for the rest of the execution, covering the whole stop/modify/start window of `pydhcpd`, and released on exit. | **Dos locks, dos propósitos.** `/var/lock/uhmleases.lock` solo impide que se ejecute una segunda copia del mismo script: si ya está tomado, la corrida registra `INFO: another uhmleases execution is in progress -skip` y sale con 75. `/var/lock/uhmd-cycle.lock` es el lock del mecanismo, compartido con `uhmd.sh` y con el guardado de ACL del panel. Se toma siempre, sin importar quién invoque el script — el ciclo del daemon, `uhmreload.sh`, o una corrida manual — porque la protección le corresponde al script que escribe, no a quien lo llama. La espera está acotada a 10 segundos; si el lock sigue tomado, la corrida registra `INFO: uhmd-cycle.lock busy -skip` y sale con 75, sin hacer cambios. Una vez tomado, se conserva durante el resto de la ejecución, cubriendo toda la ventana de detención, modificación y arranque de `pydhcpd`, y se libera al salir. |
| Missing file and failures | If <code>uhmleases.sh</code> is missing, <code>uhmreload.sh</code> aborts with <code>ERROR: uhmleases.sh not found -abort</code>. If it fails when run, the reload also aborts with an <code>ERROR</code>. | Si falta <code>uhmleases.sh</code>, <code>uhmreload.sh</code> aborta con <code>ERROR: uhmleases.sh not found -abort</code>. Si falla al ejecutarse, la recarga también aborta con un <code>ERROR</code>. |
| Configuration backup | Immediately before replacing `pydhcpd.conf`, the script saves the previous file as `pydhcpd.conf.bak`. It restores the backup if the daemon fails to start with the new configuration. | Justo antes de reemplazar `pydhcpd.conf`, el script guarda el archivo anterior como `pydhcpd.conf.bak`. Restaura esa copia si el demonio no arranca con la nueva configuración. |

##### ACL sources

| Path | Role | Rol |
|---|---|---|
| `/etc/acl/mac-limited.txt` | Authorized — through Squid with `SQUID=on` | Autorizados — por Squid con `SQUID=on` |
| `/etc/acl/mac-unlimited.txt` | Authorized — bypass restrictions | Autorizados — sin restricciones |
| `/etc/pydhcp/acl/blockdhcp.txt` | Blocked clients | Clientes bloqueados |
| `/etc/uhm/acl/uhm-grace.txt` | Grace-period clients | Período de gracia |
| `/etc/uhm/acl/uhm-auth.txt` | Hotspot — voucher active | Hotspot — voucher activo |

##### Entry format

```text
Standard      : a;MAC;IP;HOSTNAME;
Hotspot       : a;MAC;IP;HOSTNAME;END_TIME_EPOCH;
Grace         : a;MAC;IP;HOSTNAME;FIRST_SEEN_EPOCH;
```

###### Entry format notation

| Notation | Meaning | Significado |
|----------|---------|-------------|
| Leading `a` | Marks a well-formed, active entry -- any other leading character is treated as malformed (see ACL priority order). There is no opposite value (no `i`/`d`/etc.) | Marca una entrada activa y bien formada -- cualquier otro carácter inicial se trata como malformado (ver ACL priority order). No existe un valor opuesto (no hay `i`/`d`/etc.) |
| Leading `#` (comment out) | Deactivates an entry -- comment out the whole line (e.g. `#a;MAC;IP;HOSTNAME;`) instead of changing the `a` itself. Only valid in `mac-*.txt` and `uhm-auth.txt`, the only two lists that ever produce a fixed-address `host { }` block in `pydhcpd.conf`; a commented entry there loses its fixed address and joins the same `blockdhcp` deny class as `blockdhcp.txt`, without being written to that file. In `uhm-auth.txt`, this only affects DHCP-level treatment -- it does NOT exempt the entry from expiring by `END_TIME_EPOCH`; `mac-*.txt` has no such field, so there's nothing to expire there | Desactiva una entrada -- comenta la línea completa (p.ej. `#a;MAC;IP;HOSTNAME;`) en vez de cambiar la `a` misma. Solo es válido en `mac-*.txt` y `uhm-auth.txt`, las únicas dos listas que producen un bloque `host { }` de dirección fija en `pydhcpd.conf`; una entrada comentada ahí pierde su dirección fija y entra en la misma clase de denegación `blockdhcp` que `blockdhcp.txt`, sin escribirse en ese archivo. En `uhm-auth.txt`, esto solo afecta el tratamiento a nivel DHCP -- NO exime a la entrada de vencer por `END_TIME_EPOCH`; `mac-*.txt` no tiene ese campo, así que ahí no hay nada que vencer |
| `#` in `blockdhcp.txt`, `uhm-grace.txt`, lease removal queue | Not supported -- these lists have no active/inactive concept (`blockdhcp.txt` is already a terminal deny state, `uhm-grace.txt` is purely temporary/self-expiring, and the lease removal queue is a working list with no `a;`/`#a;` syntax at all). A `#`-prefixed line in any of them is treated as malformed and dropped from the file, same as any other invalid line | No soportado -- estas listas no tienen concepto de activo/inactivo (`blockdhcp.txt` ya es un estado terminal de denegación, `uhm-grace.txt` es puramente temporal y autoexpira, y la cola de remoción de leases es una lista de trabajo sin sintaxis `a;`/`#a;` en absoluto). Una línea con `#` en cualquiera de ellas se trata como malformada y se elimina del archivo, igual que cualquier otra línea inválida |

> **⚠️ WARNING -- hand-editing an authorization list:** `mac-*.txt` and `uhm-auth.txt` are the two lists that grant access, and they are the only two where a malformed line **aborts the reload** instead of being dropped. That is deliberate: silently deleting a line there would revoke a device's access — or a paying guest's — with nothing on record but its disappearance. A typo while commenting or uncommenting an entry stops `uhmleases.sh` with an `ERROR` naming the file and the line number, `pydhcpd.conf` is not rebuilt, and the firewall keeps the previous state until you fix it. Check the log after editing either file by hand: `tail -f /var/log/uhm.log`. The remaining lists (`blockdhcp.txt`, `uhm-grace.txt`, the lease removal queue) are derived and transient — they authorize nothing, so a bad line there is dropped and the run continues.
>
> **⚠️ WARNING -- editar a mano una lista de autorización:** `mac-*.txt` y `uhm-auth.txt` son las dos listas que conceden acceso, y las dos únicas donde una línea malformada **aborta el reload** en vez de eliminarse. Es deliberado: borrar en silencio una línea ahí le quitaría el acceso a un dispositivo — o a un invitado que pagó su voucher — sin más constancia que su desaparición. Un error de tecleo al comentar o descomentar una entrada detiene `uhmleases.sh` con un `ERROR` que nombra el archivo y el número de línea, `pydhcpd.conf` no se reconstruye, y el firewall conserva el estado anterior hasta que usted lo corrija. Revise el log después de editar a mano cualquiera de esos dos archivos: `tail -f /var/log/uhm.log`. Las demás listas (`blockdhcp.txt`, `uhm-grace.txt`, la cola de remoción de leases) son derivadas y transitorias — no autorizan nada, así que una línea mala ahí se elimina y la corrida sigue.

##### Malformed lines and duplicates

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Both are covered per list in ACL priority order -- which list aborts the reload and which one drops the line and continues, and which side loses a duplicate. Not repeated here. Apart from that check, <code>uhmd.sh</code> makes its own pass every cycle, far more often than a reload:
    </td>
    <td style="width: 50%; vertical-align: top;">
      Ambos están cubiertos por lista en ACL priority order -- qué lista aborta el reload y cuál descarta la línea y continúa, y qué lado pierde un duplicado. No se repite aquí. Aparte de esa verificación, <code>uhmd.sh</code> hace su propia pasada en cada ciclo, mucho más frecuente que un reload:
    </td>
  </tr>
</table>

| File | Description | Descripción |
|---|---|---|
| `blockdhcp.txt` | The `dedup` step recovers a line if MAC/IP/hostname can still be parsed out validly (e.g. a missing trailing `;`); otherwise it discards it rather than writing it back broken. | El paso `dedup` recupera la línea si aún se pueden extraer MAC, IP y hostname válidos (ej. falta el `;` final); si no, la descarta en vez de reescribirla rota. |
| `uhm-auth.txt` | The `expire` step releases a line with a malformed `END_TIME_EPOCH` like an expired one. With no readable expiry the entry cannot be sustained, and keeping it would hold a hotspot IP forever if the client never reassociates. It repairs itself: a client whose voucher is still valid is promoted again next cycle, with an `END_TIME_EPOCH` from UniFi. | El paso `expire` libera una línea con `END_TIME_EPOCH` malformado igual que una vencida. Sin vencimiento legible la entrada no se puede sostener, y conservarla retendría una IP del hotspot para siempre si el cliente no vuelve a asociarse. Se autorrepara: un cliente cuyo voucher sigue vigente vuelve a promoverse en el ciclo siguiente, con un `END_TIME_EPOCH` que viene de UniFi. |
| `mac-*.txt` | Never rewritten by `uhmd.sh`. | `uhmd.sh` nunca lo reescribe. |
| `uhm-queue.txt` | `uhmd.sh` cleans it, adds entries and publishes it. | `uhmd.sh` lo depura, le agrega entradas y lo publica. |

##### Why uhmleases.sh stops/starts pydhcpd instead of reloading it

| Aspect | Description | Descripción |
|--------|--------------|-------------|
| Reason for stop/start | Stopping guarantees exclusive access to the leases file while it's rewritten, avoiding a race with a lease the daemon might be persisting at that instant | Detenerlo garantiza acceso exclusivo al archivo de leases mientras se reescribe, evitando una carrera con un lease que el daemon pudiera estar persistiendo en ese instante |
| Trade-off | Brief DHCP downtime on every ACL change, accepted for write safety | Breve corte de DHCP en cada cambio de ACL, aceptado a cambio de seguridad en la escritura |

##### Installation

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      When several interfaces are available, select the LAN interface from the list. Installation aborts with <code>ERROR: ... -abort</code> if the selected LAN has no configured IPv4 address. Select an address when several exist. The network and mask come from that address and its actual prefix. These installers do not configure network interfaces. Explicit interface/address values supplied by a parent installer reuse its selection.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Si existen varias interfaces, selecciona LAN desde la lista. La instalación aborta con <code>ERROR: ... -abort</code> si LAN no tiene IPv4 configurada. Selecciona una dirección cuando existan varias. La red y máscara proceden de esa dirección y su prefijo real. Estos instaladores no configuran interfaces. Los valores explícitos enviados por otro instalador reutilizan su selección.
    </td>
  </tr>
</table>

```bash
# uhmleases.sh is deployed automatically by uhmsetup.sh to /etc/uhm/core/
# Configuration: /etc/pydhcp/pydhcp.env first, then /etc/uhm/uhm.env
# No manual setup required — run uhmsetup.sh to configure everything
```

##### Configuration variables

Network/DHCP keys come from `pydhcp.env`; hotspot keys come from `uhm.env`. / Las claves de red/DHCP proceden de `pydhcp.env`; las del hotspot, de `uhm.env`.

| Variable | Default | Description | Descripción |
|----------|---------|-------------|-------------|
| `SERVER_IP` | *(from pydhcp.env)* | DHCP server IP address | Dirección IP del servidor DHCP |
| `SERV_SUBNET` | *(from pydhcp.env)* | Network subnet | Subred de red |
| `SERV_BROADCAST` | *(from pydhcp.env)* | Broadcast address | Dirección de broadcast |
| `SERV_MASK` | *(from pydhcp.env)* | Netmask | Máscara de red |
| `SERV_INI_RANGE_BLOCK` | *(from pydhcp.env)* | Start of block pool IP range | Inicio del rango de IP del pool de bloqueo |
| `SERV_END_RANGE_BLOCK` | *(from pydhcp.env)* | End of block pool IP range | Fin del rango de IP del pool de bloqueo |
| `SERV_DNS` | *(from pydhcp.env)* | DNS servers (comma-separated) | Servidores DNS (separados por coma) |
| `SERV_DOMAIN` | *(from pydhcp.env)* | Domain name sent to clients, written into `pydhcpd.conf` as `option domain-name` | Nombre de dominio enviado a los clientes, escrito en `pydhcpd.conf` como `option domain-name` |
| `ACL_PATH` | *(from pydhcp.env)* | Shared ACL directory (`/etc/acl`), containing `mac-*.txt` | Directorio ACL compartido (`/etc/acl`), que contiene `mac-*.txt` |
| `ACL_DHCP_PATH` | *(from pydhcp.env)* | DHCP ACL directory | Directorio ACL de DHCP |
| `UHM_PATH` | /etc/uhm | Hotspot working directory | Directorio de trabajo del hotspot |
| `ACL_MAC_LIMITED` | *(from pydhcp.env)* | Limited clients | Clientes limitados |
| `ACL_MAC_UNLIMITED` | *(from pydhcp.env)* | Unrestricted clients | Clientes sin restricciones |
| `UHM_MACAUTH` | /etc/uhm/acl/uhm-auth.txt | Hotspot authorized -- UHM's own | Autorizados del hotspot -- propia de UHM |
| `ACL_BLOCK_FILE` | *(from pydhcp.env)* | Blocked clients | Clientes bloqueados |
| `UHM_GRACE` | /etc/uhm/acl/uhm-grace.txt | Grace period clients -- UHM's own | Clientes en período de gracia -- propia de UHM |
| `BLOCKDHCP_GRACE_SECONDS` | 86400 | Grace period duration (seconds, 24h). On expiry the MAC moves to `blockdhcp.txt` on the next reload, not at the instant the timer runs out | Duración del período de gracia (segundos, 24h). Al expirar, la MAC pasa a `blockdhcp.txt` en el siguiente reload, no en el instante en que vence el contador |
| *(derived)* | `AUTHORIZED_LEASE_TIME` / 60 | `authorize-guest` duration in minutes for `mac-*.txt` MACs UniFi reports unauthorized -- taken from pydhcp's own lease time, not a separate UHM value | Duración de `authorize-guest` en minutos para MACs de `mac-*.txt` que UniFi reporta sin autorizar -- tomada del propio lease time de pydhcp, no es un valor aparte de UHM |
| `CLEANUP_INTERVAL` | *(from pydhcp.env)* | Cleanup frequency and pool lease time (seconds) | Frecuencia de limpieza y tiempo de lease del pool (segundos) |
| `AUTHORIZED_LEASE_TIME` | *(from pydhcp.env)* | Lease duration for authorized clients (30 days) | Duración del lease para clientes autorizados (30 días) |
| `QUARANTINE_DURATION` | *(from pydhcp.env)* | Seconds an IP is held out of the pool after a `ping-check` conflict, written into `pydhcpd.conf` as `abandon-lease-time` (default `60`). DHCPDECLINE does not apply: `uhmleases.sh` always writes `deny declines;` | Segundos que una IP se aparta del pool tras un conflicto de `ping-check`, escrito en `pydhcpd.conf` como `abandon-lease-time` (default `60`). DHCPDECLINE no aplica: `uhmleases.sh` siempre escribe `deny declines;` |
| `WPAD_ENABLED` | *(from pydhcp.env)* | PAC probe before DHCP option 252. See Config Reference | Comprobación del PAC antes de la opción DHCP 252. Ver Config Reference |
| `WPAD_PORT` | *(from pydhcp.env)* | TCP port of the Apache VirtualHost serving `wpad.pac` (default `18800`). The reference firewall rules read `WPAD_PORT` from `pydhcp.env` | Puerto TCP del VirtualHost de Apache que sirve `wpad.pac` (default `18800`). Las reglas de firewall de referencia leen `WPAD_PORT` desde `pydhcp.env` |
| `PING_CHECK_ENABLED` | *(from pydhcp.env)* | Ping IP before OFFER to detect conflicts. Set to `false` in environments with strict ICMP firewall rules | Hacer ping a la IP antes del OFFER para detectar conflictos. Configurar en `false` en entornos con reglas de firewall ICMP estrictas |
| `PING_TIMEOUT_SECONDS` | *(from pydhcp.env)* | Seconds to wait for the ICMP reply before giving up and sending the OFFER, written into `pydhcpd.conf` as `ping-timeout` (default `1`) | Segundos a esperar la respuesta ICMP antes de desistir y enviar el OFFER, escrito en `pydhcpd.conf` como `ping-timeout` (default `1`) |

##### Configuration sources and validation

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Variables marked (from pydhcp.env) live in <code>/etc/pydhcp/pydhcp.env</code> and are read from there at runtime -- they are never copied into <code>uhm.env</code>, so a change in that file reaches uhm without a re-install. <code>uhmsetup.sh</code> never asks for them. Most other variables have sensible defaults and can be modified directly in <code>uhm.env</code>, but the ACL paths and the lease file have none, and neither does <code>BLOCKDHCP_GRACE_SECONDS</code> in Hotspot mode: <code>uhmtool.sh</code> aborts if any of them is missing. In Manual mode that key stays empty.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Las variables marcadas como (from pydhcp.env) viven en <code>/etc/pydhcp/pydhcp.env</code> y se leen de ahí en cada ejecución -- nunca se copian a <code>uhm.env</code>, así que un cambio en ese archivo llega a uhm sin reinstalar. <code>uhmsetup.sh</code> nunca las pregunta. La mayoría de las demás tienen valores predeterminados sensatos y pueden modificarse directamente en <code>uhm.env</code>, pero las rutas de ACL y el archivo de concesiones no los tienen, ni tampoco <code>BLOCKDHCP_GRACE_SECONDS</code> en modo Hotspot: <code>uhmtool.sh</code> aborta si falta alguna. En modo Manual esa clave queda vacía.
    </td>
  </tr>
</table>

##### Supported directives

| Directive | Description | Descripción |
|-----------|-------------|-------------|
| `authoritative;` | Allows NAK replies for addresses the server cannot grant. REQUEST messages selecting another server are discarded | Permite respuestas NAK para direcciones que el servidor no puede conceder. Los mensajes REQUEST que seleccionan otro servidor se descartan |
| `cleanup-interval N;` | How often (seconds) expired leases are removed from memory (controlled via `CLEANUP_INTERVAL` in `pydhcp.env`) | Frecuencia (segundos) con que se eliminan leases expirados de memoria (controlado via `CLEANUP_INTERVAL` en `pydhcp.env`) |
| `abandon-lease-time N;` | Seconds an IP is held out of the pool after a `ping-check` conflict (controlled via `QUARANTINE_DURATION` in `pydhcp.env`) | Segundos que una IP se aparta del pool tras un conflicto de `ping-check` (controlado via `QUARANTINE_DURATION` en `pydhcp.env`) |
| `server-identifier IP;` | IP the server uses to identify itself in DHCP replies | IP con la que el servidor se identifica en las respuestas DHCP |
| `deny duplicates;` | Reuses an existing dynamic lease during DISCOVER instead of allocating another address for that MAC | Reutiliza una concesión dinámica existente durante DISCOVER, en lugar de asignar otra dirección para esa MAC |
| `deny declines;` | Ignore DHCPDECLINE messages | Ignora mensajes DHCPDECLINE |
| `ping-check true\|false;` | Ping IP before OFFER to detect conflicts (controlled via `PING_CHECK_ENABLED` in `pydhcp.env`) | Ping a la IP antes del OFFER para detectar conflictos (controlado via `PING_CHECK_ENABLED` en `pydhcp.env`) |
| `ping-timeout N;` | Seconds to wait for the ICMP reply before giving up and sending the OFFER (controlled via `PING_TIMEOUT_SECONDS` in `pydhcp.env`); default `1` | Segundos a esperar la respuesta ICMP antes de desistir y enviar el OFFER (controlado via `PING_TIMEOUT_SECONDS` en `pydhcp.env`); default `1` |
| `option wpad ...;` | Advertises the PAC URL through DHCP option 252. `uhmleases.sh` generates it according to `WPAD_ENABLED` and the HTTP probe result | Anuncia la URL del PAC mediante la opción DHCP 252. `uhmleases.sh` la genera según `WPAD_ENABLED` y el resultado de la consulta HTTP |
| `subnet ... { pool { ... } }` | Subnet declaration with dynamic block pool | Declaración de subred con pool de bloqueo dinámico |
| `host NAME { hardware ethernet MAC; fixed-address IP; }` | Static host reservation from ACL files | Reserva estática de host desde archivos ACL |
| `class "blockdhcp" { ... }` / `subclass "blockdhcp" ...` | MAC-based DHCP block list | Lista de bloqueo DHCP por MAC |
| `min-lease-time`, `default-lease-time`, `max-lease-time` | Lease duration controls | Control de duración de leases |
| `option routers`, `option broadcast-address`, `option domain-name-servers`, `option domain-name` | Standard DHCP options | Opciones DHCP estándar |

> **⚠️ WARNING -- Classes, pools and customization:** `uhmleases.sh` writes only the directives above. Any class or pool added by hand to `pydhcpd.conf` is discarded on the next run. To add them, edit `uhmleases.sh` and reapply the change after each `--update`.
>
> **⚠️ WARNING -- Clases, pools y personalización:** `uhmleases.sh` solo escribe las directivas anteriores. Cualquier clase o pool añadido a mano a `pydhcpd.conf` se descarta en la siguiente ejecución. Para añadirlos, edite `uhmleases.sh` y vuelva a aplicar el cambio tras cada `--update`.

##### Duplicate guard

| Aspect | Description | Descripción |
|---|---|---|
| List order | Before any processing, every list is sorted by its key and lines repeated exactly are removed, logged as `INFO: <list>: N duplicate(s) removed -fixed`. `mac-*.txt` and `uhm-auth.txt` sort by IP, `blockdhcp.txt` and `uhm-grace.txt` by line, and the queue by MAC. A list already in order is not rewritten. | Antes de cualquier procesamiento, cada lista se ordena por su clave y se eliminan las líneas repetidas de forma exacta, con el registro `INFO: <lista>: N duplicate(s) removed -fixed`. `mac-*.txt` y `uhm-auth.txt` se ordenan por IP, `blockdhcp.txt` y `uhm-grace.txt` por línea, y la cola por MAC. Una lista ya ordenada no se reescribe. |
| Scope | This guard catches what list order cannot fix: the same MAC, IP or hostname on lines that differ. It stays as an additional protection. | Esta guarda atrapa lo que el orden de listas no puede corregir: la misma MAC, IP o hostname en líneas distintas. Se mantiene como protección adicional. |
| When it runs | Twice: right after normalization, to catch a hand-edited file before anything touches it, and again at the very end of the run, to catch a mistake made by the script's own processing in between. | Dos veces: justo después de la normalización, para atrapar un archivo editado a mano antes de que nada lo toque, y otra vez al final de la corrida, para atrapar un error del propio procesamiento del script. |
| Which list wins | See ACL priority order. | Ver ACL priority order. |
| Comparison | On the value alone — a commented (`#a;`) line counts the same as an active one. | Solo por el valor — una línea comentada (`#a;`) cuenta igual que una activa. |

```text
2026-09-25 13:43:38	WARNING	uhmreload failed (code 1), back off -alert
2026-09-25 13:43:38	ERROR	[2/2] trace: uhmleases-failure.trace -abort
2026-09-25 13:43:38	ERROR	[1/2] uhmleases.sh failed (exit 1)
2026-09-25 13:43:38	ERROR	mac-*.txt duplicate entry -abort
2026-09-25 13:43:38	WARNING	duplicate hostname p-10 -alert
2026-09-25 13:43:38	WARNING	duplicate IP 192.0.2.166 -alert
2026-09-25 13:43:38	WARNING	duplicate MAC 02:00:00:00:00:01 -alert
```

> As shown in LogView: newest line first, with date, level and message in separate columns. In `/var/log/uhm.log` the order is the reverse and each line reads `DATE LEVEL: message`.
>
> Tal como se ve en LogView: la línea más reciente arriba, con fecha, nivel y mensaje en columnas separadas. En `/var/log/uhm.log` el orden es el inverso y cada línea se lee `FECHA NIVEL: mensaje`.

```text
2026-08-25 10:00:00 INFO: dup MAC aa:bb:cc:dd:ee:01 in blockdhcp.txt -fixed
```

##### IP range guard

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>This guard checks IP ranges independently of the duplicate guard. Both guards run before and after the pydhcpd stop→modify→start cycle.</li><li>It reads administrator-managed <code>mac-*.txt</code> files under <code>ACL_PATH</code>. It checks entries starting with <code>a;</code> whose IP is nonempty and matches the IPv4 format; other entries are skipped by this guard. These lists have no reserved range in <code>uhm.env</code>.</li><li>The reserved hotspot range comes from <code>UHM_INI_RANGE</code>/<code>UHM_END_RANGE</code> in <code>uhm.env</code>, for <code>uhm-auth.txt</code>. It is checked only in Hotspot mode. The block pool comes from <code>SERV_INI_RANGE_BLOCK</code>/<code>SERV_END_RANGE_BLOCK</code> in <code>pydhcp.env</code>, for <code>uhm-grace.txt</code>/<code>blockdhcp.txt</code>.</li><li>It rejects an IP outside the LAN subnet, equal to the network or broadcast address, equal to <code>SERVER_IP</code>, or inside either reserved range. A conflicting IP is rejected even if no guest currently holds it. Each conflict logs a specific <code>WARNING</code> with the MAC; after checking the entries, any conflict produces <code>ERROR: mac-*.txt IP conflict -abort</code> and <code>exit 1</code>.</li><li>If neither guard detects a problem on the first pass, execution continues to the pydhcpd stop→modify→start cycle. The final pass checks the resulting ACLs again.</li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <ul><li>Esta guarda comprueba rangos IP independientemente de la guarda de duplicados. Ambas guardas se ejecutan antes y después del ciclo detener→modificar→arrancar de pydhcpd.</li><li>Lee los archivos <code>mac-*.txt</code> administrados por el administrador en <code>ACL_PATH</code>. Comprueba las entradas que empiezan por <code>a;</code> cuya IP no está vacía y cumple el formato IPv4; esta guarda omite las demás entradas. Estas listas no tienen un rango reservado en <code>uhm.env</code>.</li><li>El rango reservado del hotspot procede de <code>UHM_INI_RANGE</code>/<code>UHM_END_RANGE</code> en <code>uhm.env</code>, para <code>uhm-auth.txt</code>. Solo se comprueba en modo Hotspot. El pool de bloqueo procede de <code>SERV_INI_RANGE_BLOCK</code>/<code>SERV_END_RANGE_BLOCK</code> en <code>pydhcp.env</code>, para <code>uhm-grace.txt</code>/<code>blockdhcp.txt</code>.</li><li>Rechaza una IP fuera de la subred LAN, igual a la dirección de red o broadcast, igual a <code>SERVER_IP</code> o incluida en cualquiera de los rangos reservados. Rechaza la IP en conflicto aunque ningún invitado la tenga asignada. Cada conflicto registra un <code>WARNING</code> específico con la MAC; al terminar la comprobación, cualquier conflicto produce <code>ERROR: mac-*.txt IP conflict -abort</code> y <code>exit 1</code>.</li><li>Si ninguna guarda detecta un problema en la primera pasada, la ejecución continúa hacia el ciclo detener→modificar→arrancar de pydhcpd. La pasada final vuelve a comprobar las ACL resultantes.</li></ul>
    </td>
  </tr>
</table>

```text
2026-07-18 20:32:50 WARNING: aa:bb:cc:dd:ee:01: IP inside hotspot range -alert
2026-07-18 20:32:50 ERROR: mac-*.txt IP conflict -abort
```

```text
2026-07-18 20:32:50 WARNING: aa:bb:cc:dd:ee:02: IP inside blockdhcp pool -alert
2026-07-18 20:32:50 ERROR: mac-*.txt IP conflict -abort
```

### Tools

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      These scripts read UHM configuration, provide data to the web interface, query UniFi and send alerts.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Estos scripts leen la configuración de UHM, proporcionan datos a la interfaz web, consultan UniFi y envían alertas.
    </td>
  </tr>
</table>

#### uhmtool.sh

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      JSON backend for the web interface. Keep the group as the first argument and pass its action as a long option. The web API constructs this option automatically; browser query parameters do not change. LogView does not use the <code>log</code> group: <code>api.php</code> reads the log itself. That group stays available in the terminal.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Backend JSON de la interfaz web. El grupo es el primer argumento y su acción usa una opción larga. La API web construye esa opción automáticamente; los parámetros del navegador no cambian. LogView no usa el grupo <code>log</code>: <code>api.php</code> lee el log por su cuenta. Ese grupo sigue disponible en la terminal.
    </td>
  </tr>
</table>

| Group | Options |
| --- | --- |
| `log` | `--tail [pos] [lines]`, `--grep <term>`, `--status` |
| `acl` | `--list`, `--read <name>`, `--write <name> [hash]` (stdin) |
| `report` | `--mac <mac>`, `--grace`, `--consistency`, `--search <query>` |
| `unifi` | `--status`, `--authorized`, `--vouchers`, `--guests`, `--unauthorized` |
| `fw` | `--read`, `--write <switch> <on\|off>` |

```bash
sudo bash /etc/uhm/tools/uhmtool.sh log --status
sudo bash /etc/uhm/tools/uhmtool.sh acl --list
```

#### uhmenv.sh

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Shared Bash reader installed at <code>/etc/uhm/tools/uhmenv.sh</code>. The installer, core scripts, configuration-reading tools and reference firewall load it with <code>source</code>. Each caller declares its own allowed keys. The reader parses <code>key=value</code> without executing the configuration, preserves passwords literally and retains the caller's log or JSON errors. File permissions and key validation remain with the caller. Installation and update deploy it before consumers; self-installing tools also copy it. Do not run it separately or schedule it in cron.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Lector Bash compartido instalado en <code>/etc/uhm/tools/uhmenv.sh</code>. El instalador, los scripts principales, las herramientas que leen configuración y el firewall de referencia lo cargan mediante <code>source</code>. Cada script declara sus claves permitidas. El lector interpreta <code>clave=valor</code> sin ejecutar la configuración, conserva literalmente las contraseñas y mantiene los errores de log o JSON del script. Los permisos y la validación de claves permanecen en el script. La instalación y la actualización despliegan el lector antes de sus consumidores; las herramientas que se instalan solas también lo copian. No se ejecuta por separado ni se programa en cron.
    </td>
  </tr>
</table>

#### uhmhotspot

| Aspect | Description | Descripción |
|---|---|---|
| Scope and authentication | **uhmhotspot.sh** is exclusive to **Hotspot**. It aborts unless `UNIFI_HOTSPOT_ENABLED=true` and `UHM_ESSID` is present and nonempty. These checks apply to the entire tool, including Check MAC. It authenticates directly against UniFi: `UNIFI_TYPE=unifi-os` uses `/api/auth/login`; `classic` uses `/api/login`. | **uhmhotspot.sh** es exclusivo de **Hotspot**. Aborta si `UNIFI_HOTSPOT_ENABLED` no es `true` o si `UHM_ESSID` falta o está vacío. Estas comprobaciones abarcan toda la herramienta, incluida Check MAC. Se autentica directamente contra UniFi: `UNIFI_TYPE=unifi-os` utiliza `/api/auth/login`; `classic` utiliza `/api/login`. |
| Datasets and menu | It queries three UniFi datasets: <ul> <li>`stat/sta`: clients currently connected.</li> <li>`stat/guest`: guests with a redeemed voucher.</li> <li>`stat/voucher`: full voucher inventory.</li> </ul> The script presents a menu with Check MAC and a submenu with six actions, described in the tables below. | Consulta tres conjuntos de datos de UniFi: <ul> <li>`stat/sta`: clientes conectados actualmente.</li> <li>`stat/guest`: invitados con un voucher canjeado.</li> <li>`stat/voucher`: inventario completo de vouchers.</li> </ul> El script presenta un menú con Check MAC y un submenú de acciones con seis opciones, que se explican en las tablas siguientes. |
| Session log | It logs to `/var/log/uhmhotspot.log` only the summary of each login and query, plus every action performed. Check MAC runs from the terminal on demand only; it produces no continuous logging. The file is truncated at the start of every run, so it holds one session at a time: this is an interactive script, not a daemon, and it needs no rotation of its own. | Registra en `/var/log/uhmhotspot.log` únicamente el resumen de cada inicio de sesión y consulta, así como cada acción ejecutada. Check MAC se ejecuta únicamente desde la terminal y bajo demanda; no genera registros continuos. El archivo se vacía al inicio de cada ejecución, así que conserva una sola sesión por vez: es un script interactivo, no un daemon, y no necesita rotación propia. |
| Configuration and required keys | <ul><li>It reads `ACL_PATH` from `/etc/pydhcp/pydhcp.env`, then reads UHM keys from `/etc/uhm/uhm.env`.</li><li>Required variables: <ul> <li>`UNIFI_CONTROLLER_URL`</li> <li>`UNIFI_USERNAME`</li> <li>`UNIFI_PASSWORD`</li> <li>`UHM_ESSID`</li> <li>`UHM_MACAUTH`</li> <li>`UNIFI_TYPE` — `unifi-os` or `classic`</li> <li>`UNIFI_SITE`</li> <li>`ACL_PATH` — `pydhcp.env`</li> </ul> Missing or empty required keys abort execution. The installer writes the site selected during installation to `UNIFI_SITE`; the script does not supply that value when the key is missing.</li></ul> | <ul><li>Lee `ACL_PATH` desde `/etc/pydhcp/pydhcp.env` y después las claves de UHM desde `/etc/uhm/uhm.env`.</li><li>Variables requeridas: <ul> <li>`UNIFI_CONTROLLER_URL`</li> <li>`UNIFI_USERNAME`</li> <li>`UNIFI_PASSWORD`</li> <li>`UHM_ESSID`</li> <li>`UHM_MACAUTH`</li> <li>`UNIFI_TYPE` — `unifi-os` o `classic`</li> <li>`UNIFI_SITE`</li> <li>`ACL_PATH` — `pydhcp.env`</li> </ul> Una clave requerida ausente o vacía aborta la ejecución. El instalador escribe en `UNIFI_SITE` el sitio elegido durante la instalación; el script no completa ese valor cuando falta la clave.</li></ul> |

##### Check MAC details

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Check MAC filters the UniFi data fetched before displaying the menu. It shows: <ul> <li><code>essid</code></li> <li><code>authorized</code></li> <li><code>is_guest</code></li> <li><code>ip</code></li> <li><code>hostname</code></li> <li><code>voucher_code</code>, when present, taken from <code>stat/guest</code>.</li> </ul> The result reflects that earlier API snapshot. Entering a MAC does not perform a new API request; time spent in the menu can make the snapshot older. It does not use local ACL or DHCP files. <br> <br> The local files are queried separately through the Local ACL reports of <code>uhmtool.sh</code>, so Check MAC and Local ACL represent different sources of information.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Check MAC filtra los datos obtenidos de UniFi antes de mostrar el menú. Muestra: <ul> <li><code>essid</code></li> <li><code>authorized</code></li> <li><code>is_guest</code></li> <li><code>ip</code></li> <li><code>hostname</code></li> <li><code>voucher_code</code>, cuando existe, obtenido de <code>stat/guest</code>.</li> </ul> El resultado refleja esa captura previa de la API. Introducir una MAC no realiza otra consulta; la espera en el menú aumenta la antigüedad de los datos. No utiliza archivos locales de ACL o DHCP. <br> <br> Los archivos locales se consultan por separado mediante los reportes Local ACL de <code>uhmtool.sh</code>, por lo que Check MAC y Local ACL representan fuentes de información diferentes.
    </td>
  </tr>
</table>

##### Action details

| Action | Description | Descripción |
|---|---|---|
| **[1] Delete unused vouchers** | Removes vouchers with `used=0` (never activated). Safe — no sessions to clean. | Elimina los vouchers con `used=0` (nunca activados). Es una acción segura porque no hay sesiones que limpiar. |
| **[2] Forget clients no voucher** | After confirmation, asks UniFi to forget guest records with no voucher code in `stat/guest`. Excludes any client listed as connected in `stat/sta` for the site, regardless of SSID, and any device managed in `mac-*.txt`. | Tras la confirmación, solicita a UniFi olvidar los registros de invitados sin código de voucher en `stat/guest`. Excluye a todo cliente que figure conectado en `stat/sta` para el sitio, en cualquier SSID, y a los dispositivos gestionados en `mac-*.txt`. |
| **[3] Delete expired vouchers** | Deletes vouchers whose `end_time` has passed, then unauthorizes active sessions and removes the clients' history linked to them. | Elimina los vouchers cuya `end_time` ya pasó, desautoriza las sesiones activas y borra el historial de los clientes vinculados. |
| **[4] Revoke by voucher code** | Revokes one voucher: deletes it if it still exists, unauthorizes active sessions, and removes the client history linked to that code. Addresses an observed UniFi inconsistency: when a voucher is manually deleted from the UniFi UI, `stat/guest` still retains session records with that `voucher_code`, allowing affected clients to reconnect without re-entering a code. Cleans everything regardless of whether the voucher still exists in `stat/voucher` or not. | Revoca un voucher específico: lo elimina si todavía existe, desautoriza las sesiones activas y borra el historial de clientes vinculado a ese código. Aborda una inconsistencia observada en UniFi: cuando se elimina manualmente un voucher desde la UI de UniFi, `stat/guest` retiene registros de sesión con ese `voucher_code`, permitiendo que los clientes afectados se reconecten sin volver a ingresar un código. Limpia todo independientemente de si el voucher aún existe en `stat/voucher` o no. |
| **[5] Forget non-voucher** | Unauthorizes and forgets every active `stat/guest` session whose `authorized_by` is not `voucher` and is not a `mac-*.txt` device. ToolView does not mark these sessions: its categories depend on the lists, not on `authorized_by`. Independent of whether the entry ever reached `uhm-auth.txt`. | Desautoriza y olvida toda sesión activa de `stat/guest` cuyo `authorized_by` no sea `voucher` y no sea un dispositivo de `mac-*.txt`. ToolView no marca estas sesiones: sus categorías dependen de las listas, no de `authorized_by`. Independiente de si la entrada llegó a `uhm-auth.txt`. |
| **[6] Purge everything** | DESTROYS all vouchers, disconnects all active guests, erases all client history -- excluding `mac-*.txt` devices, always. Requires typing `YES` to confirm. Cannot be undone. | DESTRUYE todos los vouchers, desconecta todos los invitados activos, borra todo el historial de clientes -- excluyendo siempre los dispositivos de `mac-*.txt`. Requiere escribir `YES` para confirmar. No se puede deshacer. |

##### Interactive menu example

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      At startup, the script logs in to UniFi, queries the data and displays the main menu.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Al iniciar, el script se autentica en UniFi, consulta los datos y muestra el menú principal.
    </td>
  </tr>
</table>

```bash
sudo bash /etc/uhm/tools/uhmhotspot.sh
```

```text
2026-07-30 15:04:01 INFO: uhmhotspot start...

==== Hotspot Menu ====
[1] Check MAC
[2] Actions
[q] Quit
 Select option [q]:
```

<b>[1] Check MAC</b>

```text
 Select option [q]: 1

 Enter MAC address (XX:XX:XX:XX:XX:XX, empty to cancel): 02:00:00:aa:bb:03

connected
  essid=hotspot-example
  authorized=true
  is_guest=true
  ip=192.168.20.103
  hostname=guest3-0000000002
  voucher_code=0000000002
```

<b>[2] Actions</b>

```text
 Select option [q]: 2

==== Hotspot Actions ====
[1] Delete unused vouchers    - never activated
[2] Forget clients no voucher - never used, not connected now
[3] Delete expired vouchers   - remove + forget clients
[4] Revoke by voucher code    - revoke + remove local clients
[5] Forget non-voucher        - unauthorize + forget non-voucher
[6] Purge everything          - DELETE all vouchers + history
[b] Back
 Select option [b]:
```

> None of the six actions above ever touch a `mac-*.txt` MAC -- only the VOUCHER/UNKNOWN categories from ToolView's Guest sessions report are ever eligible.
>
> Ninguna de las seis acciones de arriba toca jamás una MAC de `mac-*.txt` -- solo las categorías VOUCHER/UNKNOWN del reporte Guest sessions de ToolView son elegibles.

#### uhmalert

| Aspect | Description | Descripción |
|---|---|---|
| Alert delivery | **uhmalert.sh** is an **optional**, standalone alert watcher. It tails `/var/log/uhm.log` in real time and sends a push notification via [ntfy.sh](https://ntfy.sh) on two kinds of events: (1) loss of connectivity to the UniFi controller, after `UHM_API_FAIL_THRESHOLD` consecutive cycles (default 3), followed by a recovery notice once it's back; and (2) any other `ERROR` or `WARNING` line, or an `INFO` line ending in `-up` (a service is running again), in the shared log (from `uhmd.sh` or the `uhmreload.sh`/`uhmleases.sh`/`uhmiptables.sh` chain) — the first occurrence fires immediately, without a cycle threshold. An identical consecutive generic message is suppressed during `UHM_ALERT_DEDUP_SECONDS` (default 300 seconds). The filter remembers only the last generic message. | **uhmalert.sh** es un supervisor opcional de alertas. Sigue `/var/log/uhm.log` en tiempo real y envía notificaciones mediante [ntfy.sh](https://ntfy.sh) ante dos tipos de eventos: (1) pérdida de conexión con el controlador UniFi tras `UHM_API_FAIL_THRESHOLD` ciclos consecutivos (3 por defecto), y envía otro aviso cuando se recupera; y (2) cualquier otra línea `ERROR` o `WARNING`, o una `INFO` terminada en `-up` (un servicio volvió a funcionar), en el log compartido (de `uhmd.sh` o la cadena `uhmreload.sh`/`uhmleases.sh`/`uhmiptables.sh`) -- la primera coincidencia se envía inmediatamente, sin umbral de ciclos. Una repetición genérica consecutiva idéntica se omite durante `UHM_ALERT_DEDUP_SECONDS` (300 segundos por defecto). El filtro recuerda solamente el último mensaje genérico. |
| Difference from `serviceswatch.sh` | `serviceswatch.sh` reports stopped services and restarts them. `uhmalert.sh` reports what fails inside UHM while its services keep running. Example: the same MAC in two `mac-*.txt` files stops `uhmleases.sh`; `uhmd` and `pydhcpd` stay active, so only `uhmalert.sh` warns. If UniFi goes down, both warn: `uhmalert.sh` after the failed cycles, and `serviceswatch.sh` when it restarts it. Each one has its own log and its own ntfy topic. | `serviceswatch.sh` informa los servicios detenidos y los levanta. `uhmalert.sh` informa lo que falla dentro de UHM mientras sus servicios siguen activos. Ejemplo: la misma MAC en dos archivos `mac-*.txt` detiene `uhmleases.sh`; `uhmd` y `pydhcpd` siguen activos, así que solo avisa `uhmalert.sh`. Si se cae UniFi avisan los dos: `uhmalert.sh` tras los ciclos fallidos, y `serviceswatch.sh` cuando lo reinicia. Cada uno tiene su propio registro y su propio canal de ntfy. |
| Independent service | Runs as its own systemd service (`uhmalert.service`), independent of `uhmd.sh` — it never reads or modifies the daemon or its source, only tails the log file it already writes. `uhmd.sh` stays byte-identical to upstream whether `uhmalert` is installed or not, and the daemon runs the same with or without it. | Se ejecuta como servicio independiente de systemd (`uhmalert.service`). No lee ni modifica `uhmd.sh`: solo sigue el registro que este ya escribe. El daemon funciona igual, esté instalado `uhmalert` o no. |

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmalert.png" width="50%"></a>
</p>
<p align="center"><i>Push notifications via ntfy.sh — See Real Example</i></p>
<p align="center"><i>Notificaciones push vía ntfy.sh — Ver sección Real Example</i></p>

##### Installation

```bash
sudo bash /etc/uhm/tools/uhmalert.sh --install
```

```text
<DATE> INFO: uhmalert start...

Installing uhmalert (uhm alert)

<DATE> INFO: added 5 alert keys to /etc/uhm/uhm.env
<DATE> INFO: writing unit /etc/systemd/system/uhmalert.service

Installed and started. Check with: systemctl status uhmalert

ntfy topic: uhm-alert-x7k2m9qv4p
Install free 'ntfy' app (Android/iOS) and subscribe to the
topic above to start receiving alerts on this device

<DATE> INFO: uhmalert done
```

If the installation fails, `uhmalert.sh` removes only what it created in that run: its keys in `uhm.env`, `/etc/uhm/tools/uhmalert.sh` and `uhmalert.service`. UHM is left untouched.

Si la instalación falla, `uhmalert.sh` elimina solo lo que creó en esa ejecución: sus claves en `uhm.env`, `/etc/uhm/tools/uhmalert.sh` y `uhmalert.service`. UHM no se modifica.

##### Uninstallation

```bash
sudo bash /etc/uhm/tools/uhmalert.sh --uninstall
```

##### Alert detection and recovery

| Aspect | Description | Descripción |
|---|---|---|
| Connectivity detection | **Detection logic:** `uhmd` does not write a "cycle OK" message on every successful cycle. Its counters do not confirm controller connectivity. Instead, `uhmalert.sh` anchors on `"Could not load vouchers"` -- a line `uhmd.sh` logs exactly once per cycle when the controller is unreachable. Two such lines less than `gap_limit` apart count as consecutive failing cycles; a larger gap means cycles succeeded silently in between, and the streak resets (the same `gap_limit` is also the read timeout used to detect recovery). `gap_limit = POLL_INTERVAL + 3*UHM_API_TIMEOUT_SECONDS + UHM_ALERT_JITTER_SECONDS` (default `20 + 3*30 + 10 = 120s`) -- the `3*UHM_API_TIMEOUT_SECONDS` term covers the worst case of a failed cycle still making up to three 30s-capped API calls (vouchers, guest, sta) before it ends. | **Lógica de detección:** `uhmd` no escribe un mensaje "cycle OK" en cada ciclo exitoso. Sus contadores no confirman conectividad con el controlador. Por eso, `uhmalert.sh` detecta los fallos a partir de `"Could not load vouchers"` -- una línea que `uhmd.sh` registra exactamente una vez por ciclo cuando el controlador es inalcanzable. Dos de esas líneas separadas por menos de `gap_limit` cuentan como ciclos fallidos consecutivos; un salto mayor implica que hubo ciclos exitosos silenciosos en el medio, y la racha se reinicia (el mismo `gap_limit` es también el timeout de lectura usado para detectar la recuperación). `gap_limit = POLL_INTERVAL + 3*UHM_API_TIMEOUT_SECONDS + UHM_ALERT_JITTER_SECONDS` (default `20 + 3*30 + 10 = 120s`) -- el término `3*UHM_API_TIMEOUT_SECONDS` cubre el peor caso de un ciclo fallido que aún así hace hasta tres llamadas API con límite de 30s (vouchers, guest, sta) antes de terminar. |
| Generic alerts | Any other line starting with `ERROR:` or `WARNING:` fires immediately on its first occurrence, without a cycle threshold. Consecutive identical generic messages are suppressed during `UHM_ALERT_DEDUP_SECONDS` (default 300 seconds); only the last generic message is remembered. The log already classifies severity (`"TIMESTAMP LEVEL: message"`), shared by `uhmd.sh` and the `uhmreload.sh`/`uhmleases.sh`/`uhmiptables.sh` chain. Excludes lines already covered by the connectivity streak above (so it still waits for the threshold, not the first failure) and `"cycle lock held unexpectedly"` (expected, not a bug). | Cualquier otra línea que empiece con `ERROR:` o `WARNING:` genera una alerta inmediata en su primera coincidencia, sin umbral de ciclos. Las repeticiones genéricas consecutivas idénticas se omiten durante `UHM_ALERT_DEDUP_SECONDS` (300 segundos por defecto); solo se recuerda el último mensaje genérico. El log ya clasifica la severidad (`"TIMESTAMP NIVEL: mensaje"`), compartido entre `uhmd.sh` y la cadena `uhmreload.sh`/`uhmleases.sh`/`uhmiptables.sh`. Excluye las líneas ya cubiertas por la racha de conectividad de arriba (para que siga esperando el umbral, no el primer fallo) y `"cycle lock held unexpectedly"` (esperado, no es un bug). |
| Startup grace | <ul><li>**Startup grace:** `uhmalert.sh` itself starts at boot (systemd). If the connectivity threshold is reached while `uhmd.service` has been active for less than `UHM_ALERT_QUIET_PERIOD_SECONDS`, the alert is suppressed — UniFi Network/UniFi OS can take a while to come back up after a reboot, and the daemon's very first cycles fail before the controller is even ready to answer. Checked against `uhmd`'s own start time (via systemd), not `uhmalert`'s — so this applies correctly whether the whole machine rebooted or just `uhmd` restarted on its own. A real outage later on still alerts at the normal threshold, unaffected.</li><li>This only covers the per-cycle connectivity streak. The daemon's own *initial* login (before the first cycle even runs) is handled separately inside `uhmd.sh` itself, using its own `STARTUP_GRACE_SECONDS` window — a distinct key from `uhmalert.sh`'s (same default value, 120, but tuning one never silently affects the other) — see the "Daemon Cycle" section below. Startup login retries log at `INFO`, not `ERROR`, so they never reach this catch-all in the first place.</li></ul> | <ul><li>**Gracia de arranque:** `uhmalert.sh` arranca junto con el sistema (systemd). Si el umbral de conectividad se cumple mientras `uhmd.service` lleva menos de `UHM_ALERT_QUIET_PERIOD_SECONDS` activo, la alerta se suprime -- UniFi Network/UniFi OS puede tardar en volver a estar disponible tras un reinicio, y los primeros ciclos del daemon fallan antes de que el controlador siquiera esté listo para responder. Se verifica contra el propio inicio de `uhmd` (vía systemd), no el de `uhmalert` -- así aplica correctamente ya sea que se haya reiniciado el equipo completo o solo `uhmd` por su cuenta. Un fallo real más adelante sigue alertando con el umbral normal, sin verse afectado.</li><li>Esto solo cubre la racha de conectividad de cada ciclo. El login *inicial* del daemon (antes de que corra el primer ciclo) se maneja aparte, dentro del propio `uhmd.sh`, usando su propia ventana `STARTUP_GRACE_SECONDS` -- una clave distinta a la de `uhmalert.sh` (mismo valor por defecto, 120, pero ajustar una nunca afecta a la otra en silencio) -- ver la sección "Daemon Cycle" más abajo. Los reintentos de login de arranque quedan en nivel `INFO`, no `ERROR`, así que nunca llegan a este catch-all.</li></ul> |
| Recovery notices | **Recovery notices:** If an outage alert is pending, `INFO: UniFi backend ready (voucher/guest/sta OK)` triggers an immediate recovery notice and resets the counters. This branch does not wait for `gap_limit` or check systemd. Separately, a `gap_limit` silence window can trigger a recovery notice only while `uhmd.service` is active. This second check prevents a stopped daemon from being mistaken for recovery. | **Avisos de recuperación:** Si existe una alerta de caída pendiente, `INFO: UniFi backend ready (voucher/guest/sta OK)` genera un aviso inmediato y reinicia los contadores. Esta rama no espera `gap_limit` ni consulta systemd. Por separado, una ventana de silencio `gap_limit` puede generar un aviso solamente si `uhmd.service` está activo. Esta segunda comprobación evita confundir un daemon detenido con una recuperación. |

##### Real Example

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      A brief controller outage (restart/update) triggers exactly the sequence shown in the screenshot above. The daemon degrades gracefully on every failed cycle — <code>sessions step ... -skip</code>/<code>revoke step ... -skip</code> — instead of acting on partial data, alerts once the 3-cycle threshold is hit, and re-authenticates automatically once the controller is reachable again:
    </td>
    <td style="width: 50%; vertical-align: top;">
      Una caída breve del controlador (reinicio/actualización) dispara exactamente la secuencia del pantallazo de arriba. El daemon se degrada de forma segura en cada ciclo fallido — <code>sessions step ... -skip</code>/<code>revoke step ... -skip</code> — en vez de actuar con datos parciales, alerta al llegar al umbral de 3 ciclos, y se re-autentica solo apenas el controlador vuelve a responder:
    </td>
  </tr>
</table>

```text
2026-07-12 00:40:26 INFO: API GET stat/voucher -> HTTP 502 -skip
2026-07-12 00:40:26 INFO: Could not load vouchers (rc=empty) -skip
2026-07-12 00:40:28 INFO: API GET stat/guest -> HTTP 000 -skip
2026-07-12 00:40:28 INFO: sessions step, stat/guest unavailable -skip
2026-07-12 00:40:29 INFO: API GET stat/sta -> HTTP 000 -skip
2026-07-12 00:40:29 INFO: revoke step, stat/sta unavailable -skip
[... cycles keep failing every ~POLL_INTERVAL, same pattern ...]
2026-07-12 00:41:11 INFO: Could not load vouchers (rc=empty) -skip
2026-07-12 00:41:11 INFO: 3 failed cycles since 2026-07-12 00:40:26
[... failures continue while the controller is still down ...]
2026-07-12 00:43:13 INFO: recovery notice (no new failures)
2026-09-25 19:41:46	INFO	UniFi login OK
2026-09-25 19:41:46	INFO	session expired, re-authenticating
2026-09-25 19:33:20	INFO	vouchers=4|auth=18|grace=14|newauth=0|revoked=0
2026-09-25 19:33:20	INFO	uhmreload done
2026-09-25 19:33:20	INFO	uhmiptables done
2026-09-25 19:33:11	INFO	uhmiptables start...
2026-09-25 19:33:10	INFO	uhmleases done
2026-09-25 19:33:10	INFO	blockdhcp=112|limited=99|unlimited=35|hotspot=18|grace=14
```

##### Log interpretation

| Event | Description | Descripción |
|---|---|---|
| Controller outage | In this example, `HTTP 502` is followed by `HTTP 000` on subsequent requests. These responses show failed communication with the controller; they alone do not establish its cause. | En este ejemplo, `HTTP 502` precede a respuestas `HTTP 000` en las peticiones siguientes. Estas respuestas muestran fallos de comunicación con el controlador; por sí solas no determinan su causa. |
| Server startup | While UniFi starts, the daemon retries login with `INFO` messages. After login succeeds, data queries may still fail until the backend is ready. `uhmalert.sh` suppresses notifications during its configured startup grace period. The uhmd section shows this startup sequence. | Mientras UniFi arranca, el daemon reintenta la autenticación con mensajes `INFO`. Tras autenticarse, las consultas de datos pueden fallar hasta que el backend esté listo. `uhmalert.sh` omite notificaciones durante su período de gracia configurado. La sección uhmd muestra esta secuencia de arranque. |

> **Note:** Check the controller’s system log to investigate an unexpected outage.
>
> **Nota:** Revise el log del sistema del controlador para investigar una caída inesperada.

##### Configuration variables

Written automatically to `uhm.env` during installation. / Se escriben automáticamente en `uhm.env` durante la instalación.

| Variable | Default | Description | Descripción |
|----------|---------|-------------|-------------|
| `UHM_NTFY_TOPIC` | *(auto-generated)* | ntfy.sh topic name, e.g. `uhm-alert-x7k2m9qv4p`. Treat as a shared secret — anyone who knows it can publish to it. Never overwritten by a re-install. | Nombre del topic de ntfy.sh, ej. `uhm-alert-x7k2m9qv4p`. Trátelo como un secreto compartido — cualquiera que lo conozca puede publicar en él. Nunca se sobrescribe en una reinstalación. |
| `UHM_API_FAIL_THRESHOLD` | 3 | Consecutive failing cycles required before sending an alert | Ciclos fallidos consecutivos requeridos antes de enviar una alerta |
| `UHM_ALERT_QUIET_PERIOD_SECONDS` | 120 | Suppresses the connectivity alert while `uhmd.service` has been active for less than this long — UniFi Network/UniFi OS can take a while to come back up after a reboot, and this host often boots alongside it. Written to `uhm.env` by `uhmalert.sh --install`. Separate from `uhmd.sh`'s own `STARTUP_GRACE_SECONDS` (same default, different key, tuning one never affects the other). This is an estimate, not a measured value: tune it to how long *your* UniFi Network/UniFi OS instance actually takes to come back up after a restart. Only the startup window is affected — a real outage later in the day still alerts at the normal threshold, undiminished. | Suprime la alerta de conectividad mientras `uhmd.service` ha estado activo por menos de este tiempo — UniFi Network/UniFi OS puede tardar en volver tras un reinicio, y este host suele arrancar junto con él. Escrito en `uhm.env` por `uhmalert.sh --install`. Separada de la propia `STARTUP_GRACE_SECONDS` de `uhmd.sh` (mismo default, clave distinta, ajustar una nunca afecta a la otra). Esto es una estimación, no un valor medido: ajústelo a lo que realmente tarda *su* instancia de UniFi Network/UniFi OS en volver tras un reinicio. Solo afecta la ventana de arranque — un corte real más tarde en el día sigue alertando en el umbral normal, sin disminución. |
| `POLL_INTERVAL` | 20 | `POLL_INTERVAL` is read from the same `uhm.env` used by `uhmd.sh`. `uhmsetup.sh` asks for this value and suggests `20` seconds. `uhmalert.sh` aborts if this key is missing or invalid. | `POLL_INTERVAL` se lee del mismo `uhm.env` que utiliza `uhmd.sh`. `uhmsetup.sh` pregunta este valor y propone `20` segundos. `uhmalert.sh` aborta si falta esta clave o es inválida. |

#### serviceswatch

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <code>serviceswatch.sh</code> restarts stopped services. It is shared by PyDHCP, Proxymon, SMBStack and UHM, and a server has only one copy in <code>/etc/scr/</code>. Cron runs it every minute.<br><br>For UHM it checks <code>uhmd</code>, <code>uhmalert</code>, <code>pydhcpd</code>, <code>ulogd2</code>, <code>apache2</code> and the UniFi service, <code>uosserver</code> or <code>unifi</code>. It leaves <code>pydhcpd</code> alone while <code>uhmleases.sh</code> reloads it. It ignores services that are missing or disabled.<br><br>If a restart fails, it waits ten minutes before trying that service again. It does nothing while a project update is in progress. For <code>uhmd</code> and UniFi, the ten minutes also apply after a successful restart. UniFi is restarted only after failing for a while, because its own update stops it: ten minutes for <code>unifi</code> and twenty for <code>uosserver</code>. Meanwhile it writes an <code>INFO:</code> line every minute, such as <code>uosserver is down, waiting 3/20m</code>. Those lines are not sent to your phone; the restart is.<br><br><code>uosserver</code> is also left alone until twenty minutes after the last line of <code>/var/lib/uosserver/logs/installer.log</code>, which it writes while it updates. If that file is missing, the script says so when the wait begins.<br><br>Everything it finds goes to <code>/var/log/serviceswatch.log</code>. To receive its <code>WARNING:</code> and <code>ERROR:</code> lines on your phone, and the <code>INFO: ... -up</code> ones that report a service running again, answer yes when the installation asks. It generates an <a href="https://ntfy.sh">ntfy</a> topic of its own, shows it and saves it in <code>/etc/scr/serviceswatch.topic</code>. Subscribe to it in the ntfy app. Anyone who knows the topic can read the alerts. The same alert is not repeated within one hour. If there is no connection, it is sent when it returns. The question is asked only once per server. To answer it again, delete that file and run <code>sudo bash /etc/scr/serviceswatch.sh --install</code>. Updating keeps the file. It is not the topic of <code>UHM_NTFY_TOPIC</code>.<br><br>The installer downloads it from <a href="https://raw.githubusercontent.com/maravento/vault/master/scripts/bash/serviceswatch.sh">vault</a>. Both the installation and <code>--update</code> replace it with the current version. Uninstalling the project keeps it. If the download fails, the installer warns and continues; run <code>--update</code> later to get it. <code>sudo bash /etc/scr/serviceswatch.sh --uninstall</code> removes it only when none of the four projects remains.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <code>serviceswatch.sh</code> levanta los servicios detenidos. Lo comparten PyDHCP, Proxymon, SMBStack y UHM, y un servidor tiene una sola copia en <code>/etc/scr/</code>. Cron lo ejecuta cada minuto.<br><br>Para UHM revisa <code>uhmd</code>, <code>uhmalert</code>, <code>pydhcpd</code>, <code>ulogd2</code>, <code>apache2</code> y el servicio de UniFi, <code>uosserver</code> o <code>unifi</code>. No toca <code>pydhcpd</code> mientras <code>uhmleases.sh</code> lo recarga. Ignora los servicios que no existen o están deshabilitados.<br><br>Si un reinicio falla, espera diez minutos antes de volver a intentarlo con ese servicio. No hace nada mientras se actualiza un proyecto. Para <code>uhmd</code> y UniFi, los diez minutos rigen también después de un reinicio correcto. UniFi solo se reinicia tras un tiempo fallando, porque su propia actualización lo detiene: diez minutos para <code>unifi</code> y veinte para <code>uosserver</code>. Mientras tanto escribe una línea <code>INFO:</code> cada minuto, como <code>uosserver is down, waiting 3/20m</code>. Esas líneas no se envían al teléfono; el reinicio sí.<br><br><code>uosserver</code> tampoco se toca hasta veinte minutos después de la última línea de <code>/var/lib/uosserver/logs/installer.log</code>, que escribe mientras se actualiza. Si ese archivo no existe, el script lo indica al comenzar la espera.<br><br>Todo lo que encuentra va a <code>/var/log/serviceswatch.log</code>. Para recibir sus líneas <code>WARNING:</code> y <code>ERROR:</code> en el teléfono, y las <code>INFO: ... -up</code> que informan que un servicio volvió a funcionar, responda que sí cuando la instalación lo pregunte. Genera un canal propio de <a href="https://ntfy.sh">ntfy</a>, lo muestra y lo guarda en <code>/etc/scr/serviceswatch.topic</code>. Suscríbase a él en la aplicación ntfy. Quien conozca el canal puede leer los avisos. Un mismo aviso no se repite hasta pasada una hora. Si no hay conexión, se envía cuando vuelve. La pregunta se hace una sola vez por servidor. Para responderla de nuevo, borre ese archivo y ejecute <code>sudo bash /etc/scr/serviceswatch.sh --install</code>. Al actualizar se conserva. No es el canal de <code>UHM_NTFY_TOPIC</code>.<br><br>El instalador lo descarga de <a href="https://raw.githubusercontent.com/maravento/vault/master/scripts/bash/serviceswatch.sh">vault</a>. Tanto la instalación como <code>--update</code> lo reemplazan por la versión actual. Al desinstalar el proyecto se conserva. Si la descarga falla, el instalador avisa y continúa; ejecute <code>--update</code> después para obtenerlo. <code>sudo bash /etc/scr/serviceswatch.sh --uninstall</code> lo quita solo cuando no queda ninguno de los cuatro proyectos.
    </td>
  </tr>
</table>

```text
# /var/log/serviceswatch.log
2026-12-16 11:08:01 WARNING: uhmd is down -alert
2026-12-16 11:08:02 INFO: uhmd restarted -up
```

> To stop a service for maintenance, disable it too: `sudo systemctl disable --now uhmd`. Otherwise it starts again within a minute.
>
> Para detener un servicio por mantenimiento, deshabilítalo también: `sudo systemctl disable --now uhmd`. De lo contrario, vuelve a arrancar en un minuto.

##### UniFi backend check

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <strong>UniFi backend check:</strong> a plain <code>systemctl is-active</code> only proves the process is up, not that the application itself is healthy — the container's (or subprocess's) embedded MongoDB can fail to come up while the process keeps running, leaving every real API call broken. So once the service is confirmed active, <code>serviceswatch.sh</code> performs the same real login <code>uhmd.sh</code> itself relies on (<code>UNIFI_USERNAME</code>/<code>UNIFI_PASSWORD</code> from <code>uhm.env</code>, credentials via <code>jq</code> env and payload via <code>curl</code> stdin — never in argv). <code>HTTP 200</code> = healthy. <code>HTTP 000</code> (unreachable) or <code>5xx</code> (server error) = unresponsive, restarts the service. <code>HTTP 429</code> means the controller itself is rate-limiting login attempts — logged as a distinct warning, <strong>no restart</strong> (see <em>Controller lockout</em> below). Any other <code>4xx</code> means credentials rejected but service online — logged as a warning, <strong>no restart</strong>. Possible causes: wrong <code>UNIFI_USERNAME</code>/<code>UNIFI_PASSWORD</code> in <code>uhm.env</code>, or an account that is locked, expired, or has 2FA enabled (see <em>2FA and Remote Access</em> above). If <code>UNIFI_USERNAME</code> or <code>UNIFI_PASSWORD</code> is missing or empty, it logs a warning and skips this check.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <strong>Chequeo del backend UniFi:</strong> un simple <code>systemctl is-active</code> solo prueba que el proceso está arriba, no que la aplicación esté sana — el MongoDB embebido del contenedor (o subproceso) puede fallar al iniciar mientras el proceso sigue corriendo, dejando rota cualquier llamada real a la API. Por eso, una vez confirmado que el servicio está activo, <code>serviceswatch.sh</code> hace el mismo login real que usa <code>uhmd.sh</code> (<code>UNIFI_USERNAME</code>/<code>UNIFI_PASSWORD</code> de <code>uhm.env</code>, credenciales vía env de <code>jq</code> y payload vía stdin de <code>curl</code> — nunca en argv). <code>HTTP 200</code> = sano. <code>HTTP 000</code> (inalcanzable) o <code>5xx</code> (error de servidor) = no responde, reinicia el servicio. <code>HTTP 429</code> significa que el propio controlador está limitando la tasa de intentos de login — se registra como advertencia distinta, <strong>sin reiniciar</strong> (ver <em>Bloqueo del controlador</em> abajo). Cualquier otro <code>4xx</code> significa credenciales rechazadas pero servicio online — se registra como advertencia, <strong>sin reiniciar</strong>. Posibles causas: <code>UNIFI_USERNAME</code>/<code>UNIFI_PASSWORD</code> incorrecto en <code>uhm.env</code>, o cuenta bloqueada, caducada, o con 2FA activo (ver <em>2FA and Remote Access</em> arriba). Si <code>UNIFI_USERNAME</code> o <code>UNIFI_PASSWORD</code> falta o está vacío, registra un aviso y omite esta comprobación.
    </td>
  </tr>
</table>

##### Rejected credentials

```text
2026-07-15 17:21:03 WARNING: UniFi login HTTP 403, check uhm.env -alert
```

##### Controller lockout (HTTP 429)

```text
# from uhmd.sh, repeating every 10s during its own startup retry loop:
2026-07-31 23:57:13 INFO: UniFi login failed (HTTP 429), retry in grace
2026-07-31 23:57:23 INFO: UniFi login failed (HTTP 429), retry in grace
...
2026-07-31 23:59:04 INFO: UniFi login failed (HTTP 429), retry in grace
2026-07-31 23:59:04 ERROR: no UniFi login in 120s -abort

# from serviceswatch.sh, on its next check:
2026-07-31 23:59:15 WARNING: UniFi HTTP 429, too many logins; stop uhmd -alert
```

| Aspect | Description | Descripción |
|---|---|---|
| Controller rate limiting | `HTTP 429` means the controller is throttling login attempts -- it is not a wrong password, and restarting a service will not fix it, it can make it worse. It typically happens after several rapid failed login attempts in a short window (UniFi's own anti-brute-force protection), and it is self-sustaining: `uhmd.service` ships with `Restart=always`/`RestartSec=10`, and `uhmd.sh` itself retries login every 10s for up to `STARTUP_GRACE_SECONDS` (default 120s) before exiting -- if the controller is already rate-limiting, this loop keeps re-triggering the lockout indefinitely, and `serviceswatch.sh` feeds the same loop if it finds `uhmd.service` down and restarts it. | `HTTP 429` significa que el controlador está limitando la tasa de intentos de login -- no es una contraseña incorrecta, y reiniciar un servicio no lo arregla, puede empeorarlo. Suele ocurrir después de varios intentos fallidos rápidos en poco tiempo (protección anti-fuerza-bruta propia de UniFi), y es autosostenido: `uhmd.service` viene con `Restart=always`/`RestartSec=10`, y `uhmd.sh` reintenta el login cada 10s durante hasta `STARTUP_GRACE_SECONDS` (default 120s) antes de salir -- si el controlador ya está limitando la tasa, este loop sigue disparando el bloqueo indefinidamente, y `serviceswatch.sh` alimenta el mismo loop si encuentra `uhmd.service` caído y lo reinicia. |
| Web interface | While the lockout lasts, the UniFi reports of ToolView also fail to log in and show `UniFi login failed`. Each report adds one more attempt and extends the lockout. Avoid running them until the recovery is complete. | Mientras dura el bloqueo, los reportes de UniFi de ToolView tampoco logran iniciar sesión y muestran `UniFi login failed`. Cada reporte suma un intento más y prolonga el bloqueo. Evita ejecutarlos hasta completar la recuperación. |
| Recovery procedure | **Recovery procedure:** <ol> <li>Stop everything that can attempt a login: `sudo systemctl disable --now uhmd` (`serviceswatch.sh` ignores disabled services).</li> <li>Confirm it stays down: `sudo systemctl status uhmd` should show `inactive (dead)` and stay that way.</li> <li>Restart the controller (`sudo systemctl restart uosserver.service` for `unifi-os`, or `unifi.service` for `classic`).</li> <li>Wait -- give the controller a couple of minutes to fully come back up before trying anything against it again (`sleep 120`, or just wait and confirm via a manual browser login).</li> <li>Bring `uhmd` back up once: `sudo systemctl enable --now uhmd`, and check `/var/log/uhm.log` for `UniFi login OK`.</li> </ol> | **Procedimiento de recuperación:** <ol> <li>Detener todo lo que pueda intentar un login: `sudo systemctl disable --now uhmd` (`serviceswatch.sh` ignora los servicios deshabilitados).</li> <li>Confirmar que se queda detenido: `sudo systemctl status uhmd` debe mostrar `inactive (dead)` y quedarse así.</li> <li>Reiniciar el controlador (`sudo systemctl restart uosserver.service` para `unifi-os`, o `unifi.service` para `classic`).</li> <li>Esperar -- darle al controlador un par de minutos para terminar de arrancar antes de intentar algo contra él de nuevo (`sleep 120`, o simplemente esperar y confirmar con un login manual por navegador).</li> <li>Levantar `uhmd` una sola vez: `sudo systemctl enable --now uhmd`, y revisar `/var/log/uhm.log` buscando `UniFi login OK`.</li> </ol> |

### Web Interface

| Aspect | Description | Descripción |
|---|---|---|
| Publication and installation | <ul><li>The installer deploys the web interface automatically, without prompting. Apache publishes it through a VirtualHost on port `4048`.</li><li>It is deployed to: <br> `/var/www/uhm`</li></ul> | <ul><li>El instalador despliega la interfaz web automáticamente, sin preguntar. Apache la publica mediante un VirtualHost en el puerto `4048`.</li><li>Se despliega en: <br> `/var/www/uhm`</li></ul> |
| Views and permissions | <ul><li>The interface has four tabs: <ul> <li>LogView</li> <li>ACLView</li> <li>ToolView</li> <li>FWView</li> </ul> Apache runs the interface as `www-data`, which does not write root-owned files directly. LogView reads `/var/log/uhm.log` without `sudo`; the file is `root:www-data` with mode `640`, so any web application on the server can read it.</li><li>The other three tabs get their data from `tools/uhmtool.sh`, which runs with limited privileges through the `sudo` rule at: <br> `/etc/sudoers.d/uhmweb`</li></ul> | <ul><li>La interfaz tiene cuatro pestañas: <ul> <li>LogView</li> <li>ACLView</li> <li>ToolView</li> <li>FWView</li> </ul> Apache ejecuta la interfaz como `www-data`, un usuario que no escribe directamente archivos propiedad de `root`. LogView lee `/var/log/uhm.log` sin `sudo`; el archivo es `root:www-data` con permisos `640`, así que cualquier aplicación web del servidor puede leerlo.</li><li>Las otras tres pestañas obtienen los datos mediante `tools/uhmtool.sh`, que se ejecuta con permisos controlados por la regla de `sudo` definida en: <br> `/etc/sudoers.d/uhmweb`</li></ul> |
| Local access | Apache listens only on `127.0.0.1:4048`, and the VirtualHost accepts only `127.0.0.1`. Access the interface from the server itself or through a local tunnel. | Apache escucha únicamente en `127.0.0.1:4048` y el VirtualHost solo admite `127.0.0.1`. Acceda a la interfaz desde el propio servidor o mediante un túnel local. |

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb.png" width="100%"></a>
</p>
<p align="center"><i>Panel header and tab bar</i></p>

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      You can open each view in two ways. The URLs <code>http://localhost:4048/?tab=logview</code>, <code>?tab=aclview</code>, <code>?tab=toolview</code>, and <code>?tab=fwview</code> show the selected tab inside the panel. The paths <code>http://localhost:4048/logview/</code>, <code>/aclview/</code>, <code>/toolview/</code>, and <code>/fwview/</code> open each module without the tab bar. Both options work.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Puedes abrir cada vista de dos maneras. Las direcciones <code>http://localhost:4048/?tab=logview</code>, <code>?tab=aclview</code>, <code>?tab=toolview</code> y <code>?tab=fwview</code> muestran la pestaña dentro del panel. Las rutas <code>http://localhost:4048/logview/</code>, <code>/aclview/</code>, <code>/toolview/</code> y <code>/fwview/</code> abren cada módulo sin la barra de pestañas. Ambas opciones funcionan.
    </td>
  </tr>
</table>

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <strong>Important</strong> <ul> <li>Requires <code>apache2</code> and <code>libapache2-mod-php</code>. No other service may be listening on the port.</li> <li>The web panel listens on port <code>4048</code>, registered by <a href="https://www.iana.org/assignments/service-names-port-numbers/service-names-port-numbers.txt">IANA</a> as Unassigned.</li> <li>The VirtualHost only accepts connections from <code>127.0.0.1</code>. Open it at <code>http://localhost:4048/</code> on the server itself, or through a local tunnel (e.g. Cloudflare Tunnel with Zero Trust).</li> </ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <strong>Importante</strong> <ul> <li>Requiere <code>apache2</code> y <code>libapache2-mod-php</code>. Ningún otro servicio puede estar escuchando en el puerto.</li> <li>El panel web escucha en el puerto <code>4048</code>, registrado por <a href="https://www.iana.org/assignments/service-names-port-numbers/service-names-port-numbers.txt">IANA</a> como Sin asignar.</li> <li>El VirtualHost solo acepta conexiones desde <code>127.0.0.1</code>. Accede en <code>http://localhost:4048/</code> desde el propio servidor, o mediante un túnel local (por ejemplo, Cloudflare Tunnel con Zero Trust).</li> </ul>
    </td>
  </tr>
</table>

#### LogView

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-logview.png" width="100%"></a>
</p>
<p align="center"><i>LogView — real-time viewer for uhmd</i></p>

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      LogView lets you follow <code>/var/log/uhm.log</code> in real time. At each polling interval, it requests only the bytes added since the previous query instead of reloading the whole file. It also detects log rotation. It stops polling while the view or the browser is hidden. The first load and the search read <code>uhm.log</code> and the last rotation, <code>uhm.log.1</code>. The search also reads the compressed rotations.
    </td>
    <td style="width: 50%; vertical-align: top;">
      LogView permite consultar <code>/var/log/uhm.log</code> en tiempo real. En cada sondeo solicita por AJAX los bytes añadidos desde la consulta anterior, en lugar de volver a cargar todo el archivo. También detecta la rotación del registro. No consulta mientras la vista o el navegador están ocultos. La primera carga y la búsqueda leen <code>uhm.log</code> y la última rotación, <code>uhm.log.1</code>. La búsqueda también lee las rotaciones comprimidas.
    </td>
  </tr>
</table>

| Feature | Description | Descripción |
|---------|--------------|-------------|
| **Live polling** | AJAX polling by byte offset (1s–30s configurable). Never stalls on log rotation. | Polling AJAX por byte offset (1s–30s configurable). No se atasca con la rotación de logs. |
| **Level indicators** | Color-coded indicators, one distinct color per level: INFO (`#d1ecf1`/`#0c5460`), WARNING (`#fff3cd`/`#856404`), ERROR (`#f8d7da`/`#721c24`). | Indicadores con colores, uno distinto por nivel: INFO (`#d1ecf1`/`#0c5460`), WARNING (`#fff3cd`/`#856404`), ERROR (`#f8d7da`/`#721c24`). |
| **Cycle stats bar** | Reads the latest stats line and shows counts for vouchers, authorized clients, grace-period clients, new authorizations, and revocations. | Lee la última línea de estadísticas y muestra los contadores de vouchers, autorizados, en gracia, autorizaciones nuevas y revocaciones. |
| **Service status** | Shows the PID, uptime, and memory use reported by `systemctl status uhmd`. | Muestra el PID, el tiempo activo y el uso de memoria de `systemctl status uhmd`. |

##### Controls

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmcontrols.png" width="100%"></a>
</p>
<p align="center"><i>LogView toolbar — search box, Full log, filters, interval, Reload and LIVE indicator</i></p>

| Control | Description | Descripción |
|---------|-------------|-------------|
| <img src="./img/uhmbutton-dark.png" width="150"> <img src="./img/uhmbutton-light.png" width="150"><br> **Dark / Light mode** | Toggle with moon/sun button in the panel header. Preference saved in `localStorage` and shared by the four tabs. | Alternancia con botón luna/sol en la cabecera del panel. Preferencia guardada en `localStorage` y compartida por las cuatro pestañas. |
| <img src="./img/uhmbutton-searchbar.png" width="150"> **Search box** | Live filter on the rows already loaded. Plain substring match, case-insensitive. | Filtro en vivo sobre las filas ya cargadas. Coincidencia de subcadena literal, sin distinguir mayúsculas/minúsculas. |
| <img src="./img/uhmbutton-fulllog.png" width="150"> <img src="./img/uhmbutton-livemode.png" width="150"><br> **Full log / Live mode** | Displays the complete log file. In **Live mode**, the viewer follows the latest lines. Enter a term and press the blue button to search `uhm.log` and all its rotations, compressed ones included, oldest first; results are highlighted. The search is literal, ignores case, accepts letters, digits, spaces and `. : / @ _ -`, returns up to 3000 lines and stops after 20 seconds. Press the orange button to return to Live mode. If a search fails, a notice appears above the table and the recent log reloads. Search is disabled when the field is empty. | Muestra el archivo de registro completo. En modo **Live**, el visor sigue las líneas más recientes. Escribe un término en el campo de búsqueda y pulsa el botón azul para buscarlo en `uhm.log` y en todas sus rotaciones, comprimidas incluidas, de la más antigua a la más reciente; los resultados se resaltan. La búsqueda es literal, no distingue mayúsculas, admite letras, dígitos, espacios y `. : / @ _ -`, devuelve hasta 3000 líneas y se detiene a los 20 segundos. Pulsa el botón naranja para volver al modo Live. Si una búsqueda falla, aparece un aviso sobre la tabla y se recarga el registro reciente. Si el campo está vacío, la búsqueda queda deshabilitada. |
| <img src="./img/uhmbutton-level.png" width="150">  **Level** | Filters by log level: All levels, INFO, WARNING, ERROR. Default: All levels. | Filtra por nivel del registro: All levels, INFO, WARNING, ERROR. Por defecto: All levels. |
| <img src="./img/uhmbutton-last.png" width="150"> **Last** | Number of lines read from the end of the log: 200, 500, 1000 or 2000. Default: 200. | Cantidad de líneas leídas desde el final del log: 200, 500, 1000 o 2000. Por defecto: 200. |
| <img src="./img/uhmbutton-interval.png" width="150"> **Interval** | Polling interval for new bytes: 1s, 3s, 5s, 10s or 30s. Default: 1s. | Intervalo de sondeo de bytes nuevos: 1s, 3s, 5s, 10s o 30s. Por defecto: 1s. |
| <img src="./img/uhmbutton-reload.png" width="150"> **Reload** | Discards what is on screen and reads the log again. | Descarta lo que hay en pantalla y vuelve a leer el log. |
| <img src="./img/uhmbutton-live.png" width="150"> **LIVE / PAUSED** | Click to pause the polling and click again to resume. Paused freezes the view; no line is lost. | Se pulsa para pausar el polling y se pulsa otra vez para reanudar. En pausa la vista se congela; no se pierde ninguna línea. |

#### ACLView

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-aclview.png" width="100%"></a>
</p>
<p align="center"><i>ACLView — editor for the ACL lists</i></p>

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-aclview-menu.png" width="20%"></a>
</p>
<p align="center"><i>ACL list selector</i></p>

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Editor for the ACL lists.
      <ul><li>The selector lists the four files defined in <code>uhm.env</code> and <code>pydhcp.env</code> —<code>uhm-auth</code>, <code>uhm-grace</code>, <code>uhm-queue</code>, and <code>blockdhcp</code>— plus all <code>mac-*.txt</code> files in <code>ACL_PATH</code>. The editor cannot access other paths.</li><li>Each line is validated against the format and IP requirements for its file. A malformed line rejects the whole save and reports its line number, preventing format errors that would abort the daemon's reload chain from reaching disk.</li><li>If UHM changes the list while you edit it, the save is rejected and the list stays as it is. Press <b>Reload</b> and repeat your edit.</li><li>The previous content is kept as <code>&lt;file&gt;.bak</code>.</li><li>Editing is intended for the administrator-managed <code>mac-*.txt</code> lists. <code>blockdhcp</code> is pydhcp's block list; the administrator may remove a MAC from it to let that device reenter. The <code>uhm-*</code> lists are maintained by the daemon and <code>uhmleases.sh</code>; their contents may be rewritten or drained during normal operation. Avoid editing them by hand: any alteration may make the daemon abort the reload until the file is corrected. Conflicting active reservations in <code>uhm-auth.txt</code> — for example, one MAC assigned to different reservations or one IP assigned to different MACs — abort the reload before pydhcp is stopped, until the file is corrected.</li></ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      Editor de las listas ACL.
      <ul><li>El selector permite elegir los cuatro archivos definidos en <code>uhm.env</code> y <code>pydhcp.env</code> —<code>uhm-auth</code>, <code>uhm-grace</code>, <code>uhm-queue</code> y <code>blockdhcp</code>— y todos los archivos <code>mac-*.txt</code> de <code>ACL_PATH</code>. El editor no permite acceder a otras rutas.</li><li>Cada línea se valida según el formato y los requisitos de IP de su archivo. Una línea malformada rechaza el guardado completo e informa su número, para evitar que errores de formato que abortarían la cadena de recarga del daemon lleguen al disco.</li><li>Si UHM cambia la lista mientras la editas, el guardado se rechaza y la lista queda como está. Pulsa <b>Reload</b> y repite tu edición.</li><li>El contenido anterior se conserva como <code>&lt;archivo&gt;.bak</code>.</li><li>La edición está pensada para las listas <code>mac-*.txt</code>, que son propiedad del administrador. <code>blockdhcp</code> es la lista de bloqueo de pydhcp; el administrador puede quitar una MAC para levantar el bloqueo y permitir que vuelva a entrar al sistema. Las listas <code>uhm-*</code> son gestionadas exclusivamente por el daemon de UHM y <code>uhmleases.sh</code>. Su contenido puede reescribirse o drenarse durante la operación normal. Evite editarlas a mano: cualquier alteración puede provocar que el daemon aborte la recarga hasta que se corrija el archivo. Las reservas activas en conflicto dentro de <code>uhm-auth.txt</code> —por ejemplo, una MAC asignada a reservas distintas o una misma IP asignada a MAC diferentes— abortan la recarga antes de detener pydhcp, hasta que se corrija el archivo.</li></ul>
    </td>
  </tr>
</table>

#### ToolView

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-toolview.png" width="100%"></a>
</p>
<p align="center"><i>ToolView — local ACL and UniFi reports</i></p>

| Aspect | Description | Descripción |
|---|---|---|
| Read-only reports | All reports are read-only and generated by `tools/uhmtool.sh`. | Todos los reportes son de solo lectura y se generan mediante `tools/uhmtool.sh`. |
| Local ACL reports | **Local ACL** — The **Check MAC**, **Grace period**, **Consistency check** and **Search by IP or hostname** options read the local DHCP and ACL files: `uhm-auth.txt`, `uhm-grace.txt`, `blockdhcp.txt`, `mac-*.txt` and `pydhcpd.leases`. | **ACL local** — Las opciones **Check MAC**, **Grace period**, **Consistency check** y **Search by IP or hostname** consultan los archivos locales de DHCP y ACL: `uhm-auth.txt`, `uhm-grace.txt`, `blockdhcp.txt`, `mac-*.txt` y `pydhcpd.leases`. |
| UniFi reports | **UniFi** — The **Connection status**, **Authorized**, **Vouchers**, **Guest sessions** and **Unauthorized** options query the UniFi controller directly. | **UniFi** — Las opciones **Connection status**, **Authorized**, **Vouchers**, **Guest sessions** y **Unauthorized** consultan directamente el controlador UniFi. |
| Terminal operations | <ul><li>To check a MAC's current state from the terminal —including ESSID, authorization, `is_guest`, IP, hostname, and voucher code— run the **Check MAC** option in `uhmhotspot.sh`.</li><li>Operations that modify information, such as deleting or revoking vouchers, are performed from `uhmhotspot.sh` in the terminal. This panel is for consultation only and makes no changes.</li></ul> | <ul><li>Para consultar desde la terminal el estado actual de una MAC —ESSID, autorización, `is_guest`, IP, nombre del host y código del voucher— ejecuta la opción **Check MAC** de `uhmhotspot.sh`.</li><li>Las operaciones que modifican información, como borrar o revocar vouchers, se realizan desde `uhmhotspot.sh` en la terminal. Este panel es exclusivamente de consulta y no realiza cambios.</li></ul> |

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-toolview-menu.png" width="20%"></a>
</p>
<p align="center"><i>Report selector: Local ACL and UniFi</i></p>

##### Grace period

| Column | Description | Descripción |
|---|---|---|
| `MAC` | The MAC in an active (`a;`) entry of `uhm-grace.txt`, including entries whose grace period has expired. | La MAC de una entrada activa (`a;`) de `uhm-grace.txt`, incluidas las entradas cuyo período de gracia ya venció. |
| `IP` | The IP stored in `uhm-grace.txt`. | La IP guardada en `uhm-grace.txt`. |
| `Name` | The hostname stored in `uhm-grace.txt`. | El nombre de host guardado en `uhm-grace.txt`. |
| `Expires in` | Time left before the grace period ends. Shows `EXPIRED` once it has passed. | Tiempo que falta para que termine la gracia. Muestra `EXPIRED` cuando ya pasó. |

##### Consistency check

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">Shows only MACs with warnings. The summary counts all MACs found across the local sources. <strong>Check MAC</strong> and <strong>Search by IP or hostname</strong> use the same columns below.</td>
    <td style="width: 50%; vertical-align: top;">Muestra únicamente MAC con advertencias. El resumen cuenta todas las MAC encontradas en las fuentes locales. <strong>Check MAC</strong> y <strong>Search by IP or hostname</strong> utilizan las mismas columnas siguientes.</td>
  </tr>
</table>

| Column | Description | Descripción |
|---|---|---|
| `MAC` | The MAC the row describes. | La MAC que describe la fila. |
| `uhm-auth` | Whether the MAC has an active (`a;`) entry in `uhm-auth.txt`. | Si la MAC tiene una entrada activa (`a;`) en `uhm-auth.txt`. |
| `uhm-grace` | Whether the MAC has an active (`a;`) entry in `uhm-grace.txt`. | Si la MAC tiene una entrada activa (`a;`) en `uhm-grace.txt`. |
| `blockdhcp` | Whether the MAC has an active (`a;`) entry in `blockdhcp.txt`. | Si la MAC tiene una entrada activa (`a;`) en `blockdhcp.txt`. |
| `mac-*` | Whether any `mac-*.txt` contains an `a;` or `#a;` entry for the MAC. | Si algún `mac-*.txt` contiene una entrada `a;` o `#a;` para la MAC. |
| `leases` | Whether the MAC appears in `pydhcpd.leases`; lease expiry is not checked. | Si la MAC aparece en `pydhcpd.leases`; no se comprueba el vencimiento de la concesión. |
| `Files` | Which `mac-*.txt` files list the MAC. | Qué archivos `mac-*.txt` contienen la MAC. |
| `Grace left` | Time left in the grace period. Shows `EXPIRED` once it runs out, and `malformed` when the stored time cannot be read. | Tiempo que queda del periodo de gracia. Muestra `EXPIRED` cuando se acaba, y `malformed` cuando la hora guardada no se puede leer. |
| `Warnings` | Detected overlaps between lists, blocked MACs with lease records, or grace entries without lease records. The last condition can be normal with short leases. | Coincidencias entre listas, MAC bloqueadas con registros de concesión o entradas de gracia sin registros de concesión. Esta última condición puede ser normal con concesiones cortas. |

##### Connection status

| Column | Description | Descripción |
|---|---|---|
| `Endpoint` | The queried UniFi endpoint. | El endpoint de UniFi consultado. |
| `RC` | The response code UniFi returned. | El código de respuesta que devolvió UniFi. |
| `Entries` | How many records that endpoint returned. | Cuántos registros devolvió ese endpoint. |

##### Authorized

| Column | Description | Descripción |
|---|---|---|
| `MAC` | The authorized client's MAC address. | La dirección MAC del cliente autorizado. |
| `IP` | The fixed hotspot address it was assigned. | La dirección fija del hotspot que se le asignó. |
| `Hostname` | The hostname stored in `uhm-auth.txt`; it may include a voucher code suffix. | El nombre de host guardado en `uhm-auth.txt`; puede incluir el código del voucher al final. |
| `Voucher` | The numeric voucher code suffix from the hostname, or the code from `stat/guest` when that suffix is absent. | El código numérico al final del nombre de host o el código de `stat/guest` cuando falta ese sufijo. |
| `Status` | The voucher state returned by UniFi, or a label for a missing code or record. See the table below. | El estado del voucher devuelto por UniFi o una etiqueta por falta de código o registro. Ver la tabla siguiente. |
| `Expires` | The authorization expiry stored in `uhm-auth.txt`, displayed in the server’s local time. | El vencimiento de la autorización guardado en `uhm-auth.txt`, mostrado en la hora local del servidor. |
| `On` | Whether the MAC appears in the `stat/sta` response. | Si la MAC aparece en la respuesta de `stat/sta`. |

| Status | Description | Descripción |
|---|---|---|
| `VALID` | UniFi returned `VALID_ONE`, displayed as `VALID`. | UniFi devolvió `VALID_ONE`, mostrado como `VALID`. |
| `MULTI` | UniFi returned `VALID_MULTI` or `USED_MULTIPLE`, displayed as `MULTI`. | UniFi devolvió `VALID_MULTI` o `USED_MULTIPLE`, mostrados como `MULTI`. |
| `NO-VOUCHER` | The client carries no voucher code. | El cliente no tiene código de voucher. |
| `NO-RECORD` | The voucher has no record left in `stat/voucher`. UniFi drops it on quota exhaustion and on manual deletion alike, so the reason cannot be determined. | El voucher ya no tiene registro en `stat/voucher`. UniFi lo elimina igual por cuota agotada que por borrado manual, así que el motivo no se puede determinar. |
| `N/A` | UniFi returned the voucher without a state. | UniFi devolvió el voucher sin estado. |

##### Vouchers

| Column | Description | Descripción |
|---|---|---|
| `Code` | The voucher code guests type at the captive portal. | El código del voucher que los invitados escriben en el portal cautivo. |
| `Quota` | How many devices the voucher authorizes in total. | Cuántos dispositivos autoriza el voucher en total. |
| `Used` | How many devices have redeemed it already. | Cuántos dispositivos lo han canjeado ya. |
| `Duration` | The `duration` returned by UniFi, converted from minutes to compact days, hours and minutes, such as `90d` or `1d 01h 30m`. Shows `Unavailable` for a missing or invalid value. | La duración `duration` devuelta por UniFi, convertida de minutos a días, horas y minutos compactos, como `90d` o `1d 01h 30m`. Muestra `Unavailable` si falta el valor o es inválido. |
| `Remaining` | Time until `end_time`, calculated with the browser clock when the report is rendered and rounded up to minutes, such as `11d 01h 56m`. Shows `Expired` at expiry and `Unavailable` without a valid positive timestamp. For local rows, this is the stored authorization expiry. | Tiempo hasta `end_time`, calculado con el reloj del navegador al mostrar el reporte y redondeado hacia arriba a minutos, como `11d 01h 56m`. Muestra `Expired` al vencer y `Unavailable` sin una marca de tiempo positiva válida. Para filas locales, corresponde al vencimiento guardado de la autorización. |
| `Note` | The text written when the voucher was created. | El texto escrito al crear el voucher. |

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-toolview-voucher.png" width="100%"></a>
</p>
<p align="center"><i>Vouchers — a code rebuilt from <code>uhm-auth.txt</code> after UniFi dropped it</i></p>

> Codes missing from `stat/voucher` are rebuilt from active (`a;`) entries of `uhm-auth.txt` whose hostname ends in `-<code>`, one row per code. That list keeps only the expiry, so these rows show Code and Remaining; Duration reads Unavailable and the rest stays empty. UniFi reports a code whose quota ran out and one deleted by hand the same way, so the two cases cannot be told apart. Reported to UniFi: [community.ui.com/31faff3e](https://community.ui.com/questions/stat-guest-does-not-distinguish-manually-deleted-vouchers-from-quota-exhausted-vouchers/31faff3e-bade-4219-aa66-da8b26b73813).
>
> Los códigos ausentes de `stat/voucher` se reconstruyen desde las entradas activas (`a;`) de `uhm-auth.txt` cuyo nombre de host termina en `-<código>`, una fila por código. Esa lista solo guarda el vencimiento, así que estas filas muestran Code y Remaining; Duration muestra Unavailable y el resto queda vacío. UniFi reporta igual un código que agotó su cuota y uno borrado a mano, así que los dos casos no se distinguen. Reportado a UniFi: [community.ui.com/31faff3e](https://community.ui.com/questions/stat-guest-does-not-distinguish-manually-deleted-vouchers-from-quota-exhausted-vouchers/31faff3e-bade-4219-aa66-da8b26b73813).

##### Guest sessions

| Column | Description | Descripción |
|---|---|---|
| `MAC` | The MAC of the guest session. | La MAC de la sesión de invitado. |
| `Hostname` | The name UniFi recorded for the client. | El nombre que UniFi registró para el cliente. |
| `Authorized by` | What granted the session, as UniFi recorded it. | Qué concedió la sesión, según lo registró UniFi. |
| `Voucher` | The voucher code UniFi links to the session. | El código del voucher que UniFi vincula a la sesión. |
| `Category` | Where the MAC lives in UHM. See the table below. | Dónde vive la MAC dentro de UHM. Ver la tabla siguiente. |

| Category | Description | Descripción |
|---|---|---|
| `MANAGED` | The MAC is listed in a `mac-*.txt` file. | La MAC está en un archivo `mac-*.txt`. |
| `VOUCHER` | The MAC is listed in `uhm-auth.txt`. | La MAC está en `uhm-auth.txt`. |
| `UNKNOWN` | The MAC is in neither list. | La MAC no está en ninguna de las dos listas. |

##### Unauthorized

| Column | Description | Descripción |
|---|---|---|
| `MAC` | A MAC returned by `stat/sta` for `UHM_ESSID` with `authorized` false or absent. | Una MAC devuelta por `stat/sta` para `UHM_ESSID` con `authorized` falso o ausente. |
| `IP` | The address UniFi reports for it. | La dirección que UniFi reporta para ella. |
| `Hostname` | The name UniFi recorded for the client. | El nombre que UniFi registró para el cliente. |
| `ESSID` | The wireless network it is associated to. | La red inalámbrica a la que está asociada. |
| `Guest` | Whether UniFi treats the client as a guest. | Si UniFi trata al cliente como invitado. |

#### FWView

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">FWView turns the optional firewall blocks on or off. Each switch is a line of <code>/etc/uhm/fw/toggles.conf</code>, written through <code>uhmtool.sh</code>; the tab never sends free text. Fixed rules have no switch. See Firewall below.</td>
    <td style="width: 50%; vertical-align: top;">FWView activa o desactiva los bloques opcionales del firewall. Cada interruptor es una línea de <code>/etc/uhm/fw/toggles.conf</code>, escrita mediante <code>uhmtool.sh</code>; la pestaña nunca envía texto libre. Las reglas fijas no tienen interruptor. Ver Firewall más abajo.</td>
  </tr>
</table>

<p align="center">
  <a href="https://github.com/maravento/uhm"><img src="./img/uhmweb-firewall.png" width="100%"></a>
</p>

| Aspect | Description | Descripción |
|---|---|---|
| Switch format | <ul><li>One switch per line: <code>KEY=on</code> or <code>KEY=off</code>. <code>on</code> always means the rule applies.</li><li>The comment line above each key is its label: <code>KEY: ACTION description</code>. The action is <code>ALLOW</code>, <code>DROP</code>, <code>LIMIT</code> or <code>MODE</code>, and FWView shows it as a badge with its word and symbol.</li></ul> | <ul><li>Un interruptor por línea: <code>CLAVE=on</code> o <code>CLAVE=off</code>. <code>on</code> siempre significa que la regla se aplica.</li><li>La línea de comentario encima de cada clave es su etiqueta: <code>CLAVE: ACCIÓN descripción</code>. La acción es <code>ALLOW</code>, <code>DROP</code>, <code>LIMIT</code> o <code>MODE</code>, y FWView la muestra como insignia con su palabra y su símbolo.</li></ul> |
| When changes apply | A change is saved at once and applied on the next reload, which may take up to <code>RELOAD_SAFETY_INTERVAL_SECONDS</code> when no ACL changes. | Un cambio se guarda al instante y se aplica en el siguiente reload, que puede tardar hasta <code>RELOAD_SAFETY_INTERVAL_SECONDS</code> si no cambia ninguna ACL. |

| Key | Action | Default | Description | Descripción |
|---|---|---|---|---|
| `SQUID` | MODE | on | on: 3128/3129 intercept, off: direct 80/443 | on: intercepción 3128/3129, off: directo 80/443 |
| `PING` | ALLOW | off | Ping from the LAN to the server and the internet | Ping desde la LAN al servidor e internet |
| `BLOCKPORTS` | DROP | off | Ports listed in `blockports.txt` | Puertos listados en `blockports.txt` |
| `BOGONS` | DROP | off | Reserved and private ranges listed in `bogons.txt`, except the LAN | Rangos reservados y privados listados en `bogons.txt`, excepto la LAN |
| `SYNFLOOD` | LIMIT | on | New TCP connections | Conexiones TCP nuevas |
| `SMB` | ALLOW | on | File sharing 445 to the server | Archivos compartidos 445 hacia el servidor |
| `PRINTERS` | ALLOW | on | Printers and scanners, including Epson ENPC | Impresoras y escáneres, incluido Epson ENPC |
| `CALLS` | ALLOW | on | STUN/TURN for Teams, Meet, Zoom, WebRTC | STUN/TURN para Teams, Meet, Zoom, WebRTC |
| `EMAIL` | ALLOW | on | IMAP, POP3, SMTP submission | IMAP, POP3, envío SMTP |
| `XMPP` | ALLOW | on | Jabber 5222/5223/5269, Google FCM 5228 | Jabber 5222/5223/5269, Google FCM 5228 |
| `NTP` | ALLOW | on | Time sync to the internet | Sincronización horaria con internet |
| `KMS` | ALLOW | on | Windows activation | Activación de Windows |
| `WUDO` | LIMIT | on | Windows Update sharing to the LAN | Compartición de Windows Update solo en la LAN |
| `DISCOVERY` | ALLOW | on | mDNS, LLMNR, SSDP, WSD, IGMP | mDNS, LLMNR, SSDP, WSD, IGMP |
| `WINDOWS` | DROP | on | NetBIOS, WS-Discovery, Windows hotspot | NetBIOS, WS-Discovery, hotspot de Windows |
| `BYPASS` | DROP | on | GRE tunnels and CoAP | Túneles GRE y CoAP |
| `BROADCAST` | DROP | on | mDNS, multicast, Spotify, Dropbox, Cisco | mDNS, multicast, Spotify, Dropbox, Cisco |
| `FINAL` | DROP | on | Remaining LAN traffic (off opens the firewall) | Tráfico LAN restante (off abre el firewall) |

##### Firewall

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">The firewall is made of two files, deployed to <code>/etc/uhm/fw</code> [0700 root:root]: <code>uhmiptables.sh</code> holds the rules [0750 root:root] and <code>toggles.conf</code> holds the switches [0600 root:root]. <code>uhmreload.sh</code> runs <code>uhmiptables.sh</code> after every ACL change, and each run reads <code>toggles.conf</code> again. The switches are changed from FWView or by editing the file.</td>
    <td style="width: 50%; vertical-align: top;">El firewall está formado por dos archivos, desplegados en <code>/etc/uhm/fw</code> [0700 root:root]: <code>uhmiptables.sh</code> contiene las reglas [0750 root:root] y <code>toggles.conf</code> los interruptores [0600 root:root]. <code>uhmreload.sh</code> ejecuta <code>uhmiptables.sh</code> tras cada cambio de ACL, y cada ejecución vuelve a leer <code>toggles.conf</code>. Los interruptores se cambian desde FWView o editando el archivo.</td>
  </tr>
</table>

> **⚠️ WARNING -- The firewall belongs to the administrator:** UHM deploys `uhmiptables.sh` and `toggles.conf` once, as a base to build on. From then on both files are the administrator's, and `--update` never replaces them. A rule added to or removed from `uhmiptables.sh` with its own switch needs the same change in `toggles.conf`, or FWView will not show it.

> **⚠️ WARNING -- El firewall pertenece al administrador:** UHM despliega `uhmiptables.sh` y `toggles.conf` una sola vez, como base para construir. A partir de ahí los dos archivos son del administrador, y `--update` nunca los reemplaza. Una regla con interruptor que se agregue o quite en `uhmiptables.sh` requiere el mismo cambio en `toggles.conf`, o FWView no la mostrará.

##### Add your own switch

A switch joins two files through one key name. Example: the existing `PRINTERS` switch.

Un interruptor une dos archivos mediante un mismo nombre de clave. Ejemplo: el interruptor `PRINTERS` existente.

**1. `/etc/uhm/fw/uhmiptables.sh`: the block / el bloque**

```bash
# PRINTERS & SCANNERS
# SNMP, WSD, IPP, raw printing and Epson ENPC for macports devices
if fw_on PRINTERS on; then
    iptables -A INPUT -i "$INTERFACESv4" -p tcp -m multiport --dports 631,3910,3911,9100 -m set --match-set macports src -j ACCEPT
    # ...more rules of the same block / más reglas del mismo bloque
fi
```

**2. `/etc/uhm/fw/toggles.conf`: the switch / el interruptor**

```bash
# PRINTERS: ALLOW printers and scanners (incl. Epson ENPC)
PRINTERS=on
```

| Part | Description | Descripción |
|---|---|---|
| `if fw_on PRINTERS on; then` ... `fi` | The condition line marks the block. On every reload, the script runs from top to bottom. When it reaches this line, it looks up `PRINTERS` in `toggles.conf`. With `on`, it creates the rules inside. With `off`, it skips them all up to `fi`. | La línea de condición marca el bloque. En cada reload, el script se ejecuta de arriba abajo. Al llegar a esta línea, busca `PRINTERS` en `toggles.conf`. Con `on`, crea las reglas de dentro. Con `off`, las salta todas hasta `fi`. |
| `PRINTERS` | The key. It must be written the same in both files. If they differ, FWView shows a switch that changes nothing. | La clave. Debe escribirse igual en los dos archivos. Si difieren, FWView muestra un interruptor que no cambia nada. |
| Second `on` | The default. It applies when `toggles.conf` has no `PRINTERS` line or has an invalid value. | El valor por defecto. Se aplica si `toggles.conf` no tiene la línea `PRINTERS` o su valor no es válido. |
| `# PRINTERS: ALLOW ...` | The label FWView shows: key, action (`ALLOW`, `DROP`, `LIMIT` or `MODE`) and description. It goes on the line right above the key. | La etiqueta que muestra FWView: clave, acción (`ALLOW`, `DROP`, `LIMIT` o `MODE`) y descripción. Va en la línea justo encima de la clave. |
| `PRINTERS=on` | The current value. FWView writes `on` or `off` here. | El valor actual. FWView escribe `on` u `off` aquí. |
| Position | The block can sit on any line; no line number is used. Order still matters: iptables applies the first rule that matches. A rule placed earlier that drops the same traffic makes the block useless. | El bloque puede estar en cualquier línea; no se usa ningún número de línea. El orden sí importa: iptables aplica la primera regla que coincide. Una regla anterior que descarte el mismo tráfico deja el bloque sin efecto. |

To add your own switch, copy this pattern with a new key, for example `MYRULE`. Then run `sudo bash /etc/uhm/core/uhmreload.sh` to apply it at once, or wait for the next reload. Reload FWView to see the new switch.

Para agregar un interruptor propio, copie este patrón con una clave nueva, por ejemplo `MYRULE`. Después ejecute `sudo bash /etc/uhm/core/uhmreload.sh` para aplicarlo al momento, o espere al siguiente reload. Recargue FWView para ver el interruptor nuevo.

| Aspect | Description | Descripción |
|---|---|---|
| Fixed rules | Forwarding, NAT, policies, DHCP, DNS, UniFi ports, MAC to IP binding and the MAC classes are fixed in <code>uhmiptables.sh</code> and have no switch. Turning them off would leave the LAN without service. | Reenvío, NAT, políticas, DHCP, DNS, puertos UniFi, la vinculación MAC a IP y las clases MAC son fijos en <code>uhmiptables.sh</code> y no tienen interruptor. Apagarlos dejaría la LAN sin servicio. |
| Service ports | The ports of Squid, the Proxymon warning page and the SMBStack panel are variables in the <code>SERVICE PORTS</code> block of <code>uhmiptables.sh</code>: <code>squid_port=3128</code>, <code>squid_intercept_port=3129</code>, <code>proxymon_warn_port=18771</code> and <code>smbstack_web_port=3092</code>. If a service uses another port, edit its variable by hand. | Los puertos de Squid, de la página de avisos de Proxymon y del panel de SMBStack son variables del bloque <code>SERVICE PORTS</code> de <code>uhmiptables.sh</code>: <code>squid_port=3128</code>, <code>squid_intercept_port=3129</code>, <code>proxymon_warn_port=18771</code> y <code>smbstack_web_port=3092</code>. Si un servicio usa otro puerto, edite su variable a mano. |
| Missing or invalid values | <ul><li>A missing <code>toggles.conf</code> aborts the run with <code>ERROR: toggles.conf not found -abort</code>, before any rule changes.</li><li>A missing switch keeps its default. A value other than <code>on</code> or <code>off</code> keeps the default and logs a <code>WARNING</code>.</li><li>A file that is not regular, or not owned by root, or writable by its group or by others, aborts the run.</li></ul> | <ul><li>Si falta <code>toggles.conf</code>, la ejecución aborta con <code>ERROR: toggles.conf not found -abort</code>, antes de cambiar ninguna regla.</li><li>Un interruptor ausente usa su valor por defecto. Un valor distinto de <code>on</code> u <code>off</code> usa el valor por defecto y registra un <code>WARNING</code>.</li><li>Si el archivo no es regular, no pertenece a root o su grupo u otros pueden escribirlo, la ejecución aborta.</li></ul> |
| <code>SQUID</code> | <ul><li><code>on</code>: limited and hotspot devices browse through Squid. HTTP 80 is redirected to 3129, HTTPS goes through 3128 and direct 443 is dropped.</li><li><code>off</code>: they browse directly on 80 and 443, and the PAC port answers with a reset so browsers do not wait for a proxy.</li><li>UHM does not deploy Squid. The ports are fixed at 3128 and 3129 and no other project's configuration is read.</li></ul> | <ul><li><code>on</code>: los dispositivos limited y hotspot navegan a través de Squid. HTTP 80 se redirige a 3129, HTTPS pasa por 3128 y el 443 directo se descarta.</li><li><code>off</code>: navegan directo por 80 y 443, y el puerto PAC responde con un reset para que los navegadores no esperen un proxy.</li><li>UHM no despliega Squid. Los puertos son fijos, 3128 y 3129, y no se lee la configuración de otro proyecto.</li></ul> |
| <code>BLOCKPORTS</code>, <code>BOGONS</code> | <ul><li>With <code>on</code>, the list is read from <code>/etc/acl</code>. If it is missing or empty, it is downloaded from <code>vault/acl</code>.</li><li>Before saving a downloaded list, the firewall compares its SHA-256 with the published <code>.sha256</code> file. A failed download or verification skips that rule with <code>WARNING ... -alert</code>.</li><li>An entry of <code>bogons.txt</code> that is neither a valid CIDR nor an IPv4 address is discarded, and one <code>WARNING ... -alert</code> reports how many.</li><li>The list loads into a temporary set that replaces the active one only when it loads cleanly. If the file cannot be read, the script aborts before changing the firewall.</li><li><code>BOGONS</code> never drops the LAN range, nor traffic from the WAN's own subnet.</li><li>The direct 443 drop belongs to <code>SQUID</code>, not to <code>BLOCKPORTS</code>.</li></ul> | <ul><li>Con <code>on</code>, la lista se lee de <code>/etc/acl</code>. Si falta o está vacía, se descarga desde <code>vault/acl</code>.</li><li>Antes de guardar la lista descargada, el firewall compara su SHA-256 con el archivo <code>.sha256</code> publicado. Si la descarga o la comprobación falla, se omite esa regla y se registra <code>WARNING ... -alert</code>.</li><li>Una entrada de <code>bogons.txt</code> que no sea un CIDR válido ni una dirección IPv4 se descarta, y un <code>WARNING ... -alert</code> informa cuántas fueron.</li><li>La lista se carga en un set temporal que reemplaza al activo solo si se carga bien. Si el archivo no se puede leer, el script aborta antes de cambiar el firewall.</li><li><code>BOGONS</code> nunca descarta el rango de la LAN ni el tráfico de la subred propia de la WAN.</li><li>El descarte del 443 directo pertenece a <code>SQUID</code>, no a <code>BLOCKPORTS</code>.</li></ul> |
| <code>FINAL</code> | <code>off</code> is an emergency switch. The final drop then applies only to the WAN, so the server stays closed to the internet but the firewall is open to every LAN device. | <code>off</code> es un interruptor de emergencia. El descarte final se aplica entonces solo a la WAN, así que el servidor sigue cerrado hacia internet pero el firewall queda abierto para todos los dispositivos de la LAN. |
| Deployment and update | Both files are deployed only when missing and are never overwritten. To get a new <code>uhmiptables.sh</code>, copy it by hand from <code>config/fw/</code> or delete it before <code>--update</code>. A new version may require new keys in <code>uhm.env</code>: add them by hand, following the <code>uhm.env</code> example, before running it. | Los dos archivos se despliegan solo si faltan y nunca se sobrescriben. Para recibir un <code>uhmiptables.sh</code> nuevo, cópielo a mano desde <code>config/fw/</code> o bórrelo antes de <code>--update</code>. Una versión nueva puede requerir claves nuevas en <code>uhm.env</code>: agréguelas a mano, según el ejemplo de <code>uhm.env</code>, antes de ejecutarla. |
| Independent access controls | Client classification into grace, authorized and blocked is done by <code>uhmd</code>. Blocked MACs are denied a lease by <code>pydhcpd</code>. The captive portal is enforced by UniFi's own per-client <code>authorized</code> flag. The three keep working independently of the firewall. | La clasificación de clientes en gracia, autorizados y bloqueados la hace <code>uhmd</code>. A las MAC bloqueadas <code>pydhcpd</code> les niega el lease. El portal cautivo lo aplica el propio flag <code>authorized</code> por cliente de UniFi. Las tres cosas siguen funcionando con independencia del firewall. |
| Missing file and failures | If <code>uhmiptables.sh</code> is missing, <code>uhmreload.sh</code> aborts with <code>ERROR: uhmiptables.sh not found -abort</code>. If it fails when run, the reload also aborts with an <code>ERROR</code>. | Si falta <code>uhmiptables.sh</code>, <code>uhmreload.sh</code> aborta con <code>ERROR: uhmiptables.sh not found -abort</code>. Si falla al ejecutarse, la recarga también aborta con un <code>ERROR</code>. |

> **⚠️ WARNING -- large blocklists:** Keep large blocklists out of this script. Use `iptables` for this project's own purposes, such as allowing or denying traffic by MAC/IP and port, as well as the captive-portal redirects. Do not use `iptables` to manage large lists of domains, IP addresses, reputation or content. For that kind of filtering, specialized tools are recommended, such as `Fail2ban`, `Squid`, `Suricata`, among others. Bear in mind that `uhmiptables.sh` runs in full on every *reload*, and every *reload* stops and starts `pydhcpd`. Large lists can slow those cycles down and increase the risk of collisions while they run.

> **⚠️ WARNING -- listas de bloqueo grandes:** Mantenga las listas de bloqueo grandes fuera de este script. Use `iptables` para las funciones propias de este proyecto, como permitir o denegar tráfico por MAC/IP y puerto, así como las redirecciones del portal cautivo. No utilice `iptables` para gestionar grandes listas de dominios, direcciones IP, reputación o contenido. Para este tipo de filtrado se recomienda utilizar herramientas especializadas, como `Fail2ban`, `Squid`, `Suricata`, entre otras. Tenga en cuenta que `uhmiptables.sh` se ejecuta completamente en cada *reload*, y cada *reload* detiene y vuelve a iniciar `pydhcpd`. La presencia de listas grandes puede ralentizar estos ciclos y aumentar el riesgo de colisiones durante su ejecución.

### Logs

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <b>uhm.log</b> — The daemon, reload scripts and service monitors write their operational messages to <code>/var/log/uhm.log</code>, which is rotated via <code>/etc/logrotate.d/uhm</code> (weekly, 7 rotations, all compressed except the latest). The log stays silent during cycles with no changes. It records state changes, warnings, and errors with levels <code>INFO:</code>, <code>WARNING:</code>, or <code>ERROR:</code>. Counters and start/end markers also use <code>INFO:</code>. Lease-processing steps use <code>INFO:</code>. Cycles with log activity are enclosed by <code>INFO: uhmd cycle start</code> and <code>INFO: uhmd cycle end</code>. A daemon exit during an active cycle records <code>INFO: uhmd cycle interrupted</code> instead of the end marker. Startup messages remain outside these markers.
    </td>
    <td style="width: 50%; vertical-align: top;">
      <b>uhm.log</b> — El demonio, los scripts de recarga y los supervisores de servicios escriben sus mensajes operativos en <code>/var/log/uhm.log</code>. El archivo se rota cada semana y conserva siete copias, todas comprimidas salvo la más reciente, según <code>/etc/logrotate.d/uhm</code>. Los ciclos sin cambios no generan líneas; cuando hay cambios, advertencias o errores, el registro indica el nivel (<code>INFO:</code>, <code>WARNING:</code> o <code>ERROR:</code>). Los contadores y las marcas de inicio y fin también usan <code>INFO:</code>. Los pasos de procesamiento de concesiones usan <code>INFO:</code>. Los ciclos con actividad registrada quedan delimitados por <code>INFO: uhmd cycle start</code> e <code>INFO: uhmd cycle end</code>. Si el demonio termina durante un ciclo activo, registra <code>INFO: uhmd cycle interrupted</code> en lugar del cierre. Los mensajes del arranque quedan fuera de estos marcadores.
    </td>
  </tr>
</table>

#### Log levels

| Level | Description | Descripción |
|---|---|---|
| `ERROR:` | Exclusively for a message that aborts the current flow -- the script or the calling function stops right there, nothing after it runs. | Exclusivo para un mensaje que aborta el flujo actual -- el script o la función que lo invoca se detiene ahí mismo, nada después corre. |
| `WARNING:` | Something is seriously wrong and needs the administrator's immediate attention, but execution does not abort. Paired with `-alert` (a live condition needing supervision, e.g. a possible attack or resource saturation) or `-fallback` (the expected value, file or service was not available, and the script continued on a documented alternative path). | Algo anda mal y requiere atención inmediata del administrador, pero la ejecución no aborta. Acompañado de `-alert` (una condición en vivo que amerita supervisión, ej. un posible ataque o saturación de recursos) o `-fallback` (el valor, archivo o servicio esperado no estaba disponible, y el script siguió por un camino alterno documentado). |
| `INFO:` | Routine state changes and notifications -- everything else, including start and end markers, counters, anything skipped, defaulted, or self-healed without needing administrator attention. | Cambios de estado rutinarios y notificaciones -- todo lo demás, incluyendo marcas de inicio y cierre, contadores, lo omitido, resuelto con un valor por defecto, o auto-reparado sin necesitar atención del administrador. |

##### Notifications

| Aspect | Description | Descripción |
|---|---|---|
| Notifications | `uhmalert.sh` sends push notifications for `ERROR:` and `WARNING:` lines. PyDHCP has its own log format, described under Log levels in its README. | `uhmalert.sh` envía notificaciones push para las líneas `ERROR:` y `WARNING:`. PyDHCP tiene su propio formato de log, descrito en Log levels de su README. |

##### Log examples

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">The following examples come from different executions.</td>
    <td style="width: 50%; vertical-align: top;">Los ejemplos siguientes proceden de ejecuciones diferentes.</td>
  </tr>
</table>

```text
2026-10-17 12:00:00 WARNING: SERVER_IP missing line -alert
2026-10-17 12:00:00 ERROR: 1 key(s) invalid in pydhcp.env -abort
2026-10-17 12:00:00 INFO: uhm.log perms fixed -fixed
2026-10-17 12:00:00 INFO: No conflicting packages found
2026-10-17 12:00:00 INFO: Add your mac-*.txt files to /etc/acl/
2026-10-17 12:00:00 ERROR: [1/2] UniFi Network version: 9.9.99
2026-10-17 12:00:00 ERROR: [2/2] UniFi Network requires 10x or later -abort
2026-10-17 12:00:00 ERROR: [1/2] UniFi OS version: 4.9.99
2026-10-17 12:00:00 ERROR: [2/2] UniFi OS requires 5x or later -abort
2026-11-13 12:00:00 INFO: 02:00:00:00:00:01 192.0.2.2 guest1
2026-11-13 12:00:00 INFO: Authorized 02:00:00:00:00:01 until 2026-11-14 07:00:00
2026-11-13 12:00:00 INFO: removed MAC 02:00:00:00:00:01 from uhm-auth.txt -fixed
2026-11-13 12:00:00 INFO: blockdhcp.txt: malformed line 1; removed -fixed
```

#### Cycle markers

| Message | Meaning | Significado |
|---|---|---|
| `INFO: uhmd cycle start` | Written immediately before the first logged event of a cycle | Se escribe antes del primer evento registrado del ciclo |
| `INFO: uhmd cycle end` | The cycle returned; inspect its messages for warnings or errors | El ciclo terminó; revise sus mensajes para identificar advertencias o errores |
| `INFO: uhmd cycle interrupted` | The daemon exits during a cycle with logged activity, when its exit handler runs | El demonio termina durante un ciclo con actividad registrada y ejecuta su manejador de salida |

> Cycles without logged activity produce no markers. Daemon startup and shutdown use `uhmd start...` and `uhmd done`; these describe the process lifetime.
>
> Los ciclos sin actividad registrada no generan marcadores. El arranque y cierre del demonio usan `uhmd start...` y `uhmd done`; describen la ejecución del proceso.

#### Message reference

| Level | What happens | Qué ocurre | Example |
|---|---|---|---|
| `INFO:` | Start/end markers and per-cycle totals | Marcas de inicio y fin y totales por ciclo | `uhmleases start...` · `blockdhcp=112\|limited=99\|...` |
| `INFO:` | One line per state change | Una línea por cambio de estado | `new client X -> grace` · `Authorized X` · `kicked X` |
| `INFO: ... -skip` | The step is skipped and retried next cycle | El paso se salta y se reintenta en el siguiente ciclo | `API GET stat/sta -> HTTP 000 -skip` |
| `INFO:` | Logged once, when all three endpoints answer together | Se registra una vez, cuando los tres endpoints responden juntos | `UniFi backend ready (voucher/guest/sta OK)` |
| `WARNING: ... -fallback` | The documented default is used | Se usa el valor por defecto documentado | `toggles.conf: bad BOGONS, default -fallback` |
| `INFO: ... -fixed` | Self-healed, nothing for the admin to do | Auto-reparado, nada que el administrador deba hacer | `uhm.env perms fixed -fixed` |
| `WARNING: ... -alert` | The script can continue while the problem needs attention | El script puede continuar mientras el problema requiere atención | `pydhcpd OFFLINE -alert` · `WPAD_ENABLED=true but not served -alert` |
| `ERROR: ... -abort` | The script aborts at the reported operation | El script aborta en la operación indicada | See uhmd errors below |
| `ERROR: ... -abort` | Every offending entry is listed before aborting | Se listan todas las entradas implicadas antes de abortar | `mac-*.txt IP conflict -abort` |

#### uhmd errors

| Log | Cause | Causa |
|---|---|---|
| `ERROR: This script must be run as root -abort` | uhmd.sh was started without root | uhmd.sh se ejecutó sin root |
| `ERROR: script uhmd.sh is already running -abort` | Another uhmd.sh instance is running | Ya hay otra instancia de uhmd.sh |
| `ERROR: dependency '<PKG>' is not installed -abort` | A required package is missing. Run `uhmsetup.sh --update` | Falta un paquete requerido. Ejecute `uhmsetup.sh --update` |
| `ERROR: <FILE> not found -abort` | `pydhcp.env` or `uhm.env` does not exist | `pydhcp.env` o `uhm.env` no existe |
| `ERROR: cannot fix <FILE> perms -abort` | Owner or mode of an env file or ACL file cannot be restored | No se puede restaurar el dueño o el modo de un archivo env o ACL |
| `ERROR: cannot load uhmenv.sh -abort` | The shared helper file is missing or broken | Falta el archivo auxiliar compartido o está dañado |
| `WARNING: <KEY> missing line -alert`<br>`WARNING: <KEY> not set -alert`<br>`WARNING: <KEY> invalid <type> -alert`<br>`ERROR: <N> key(s) invalid in <FILE> -abort` | A key of `pydhcp.env` or `uhm.env` is missing, empty or malformed. All are listed, then the daemon stops | Una clave de `pydhcp.env` o `uhm.env` falta, está vacía o mal formada. Se listan todas y el demonio se detiene |
| `ERROR: hotspot range reversed in uhm.env -abort` | `UHM_INI_RANGE` is greater than `UHM_END_RANGE` | `UHM_INI_RANGE` es mayor que `UHM_END_RANGE` |
| `ERROR: hotspot range not usable in pydhcp.env subnet -abort` | The hotspot range falls outside the pydhcp subnet | El rango del hotspot queda fuera de la subred de pydhcp |
| `ERROR: [1/2] RELOAD_SAFETY_INTERVAL_SECONDS=<N>`<br>`ERROR: [2/2] reload interval minimum <M> in uhm.env -abort` | `RELOAD_SAFETY_INTERVAL_SECONDS` is below its computed minimum | `RELOAD_SAFETY_INTERVAL_SECONDS` es menor que su mínimo calculado |
| `ERROR: timeout values in uhm.env are too large -abort` | The timeout keys are so large that the minimum cannot be computed | Las claves de tiempo son tan grandes que no se puede calcular el mínimo |
| `ERROR: <DIR> is not a regular directory -abort`<br>`ERROR: <FILE> is not a regular file -abort` | An ACL path is a link, a device or another type | Una ruta ACL es un enlace, un dispositivo u otro tipo |
| `ERROR: cannot set owner of <DIR> -abort`<br>`ERROR: cannot set perms of <FILE> -abort`<br>`ERROR: cannot stat <PATH> -abort` | An ACL directory or file cannot be prepared | No se puede preparar un directorio o archivo ACL |
| `WARNING: created ACL directory <DIR> -alert`<br>`WARNING: created empty <FILE> -alert` | A missing ACL directory or file was created empty. Check whether it was deleted by mistake | Se creó vacío un directorio o archivo ACL que faltaba. Revise si se borró por error |
| `ERROR: UHM_RELOAD file missing or invalid -abort` | The reload script in `UHM_RELOAD` does not exist | El script de recarga de `UHM_RELOAD` no existe |
| `ERROR: pydhcpd down after <N>s -abort` | pydhcpd did not start within `STARTUP_GRACE_SECONDS` | pydhcpd no arrancó dentro de `STARTUP_GRACE_SECONDS` |
| `ERROR: no UniFi login in <N>s -abort` | The UniFi controller did not accept the login within `STARTUP_GRACE_SECONDS` | El controlador UniFi no aceptó el inicio de sesión dentro de `STARTUP_GRACE_SECONDS` |
| `ERROR: [1/2] cannot create temp file in /tmp`<br>`ERROR: [2/2] check space, read-only or immutable -abort` | `/tmp` is full, read-only or immutable | `/tmp` está lleno, en solo lectura o inmutable |
| `ERROR: [1/2] cannot create temp file`<br>`ERROR: [2/2] check space, read-only or immutable -abort` | The folder of the list or of `uhm.env` is full, read-only or immutable | La carpeta de la lista o de `uhm.env` está llena, en solo lectura o inmutable |
| `WARNING: cannot fix uhm.log perms -alert`<br>`WARNING: cannot fix <SCRIPT> perms -alert` | Owner or mode of the log or of a script cannot be restored | No se puede restaurar el dueño o el modo del log o de un script |
| `WARNING: no operational interface -alert` | No network interface is up at startup | Ninguna interfaz de red está activa al arrancar |
| `WARNING: WAN or LAN not UP with IPv4 -alert` | WAN or LAN was not active with an IPv4 address after 24 checks at startup. `uhmd` continues, but the firewall load fails until both are ready | La WAN o la LAN no estaba activa con dirección IPv4 tras 24 comprobaciones al arrancar. `uhmd` continúa, pero la carga del firewall falla hasta que ambas estén listas |
| `WARNING: no vouchers at startup, names without code -alert` | Vouchers did not load at startup. New guests get a name without the voucher code | Los vouchers no cargaron al arrancar. Los invitados nuevos reciben un nombre sin el código |
| `WARNING: Boot reload failed (exit <N>), check uhm.log -alert` | The first reload after startup failed | Falló la primera recarga tras el arranque |
| `WARNING: uhmreload failed (code <N>), back off -alert` | A reload failed. The next attempt waits for a new ACL change or `RELOAD_SAFETY_INTERVAL_SECONDS` | Falló una recarga. El siguiente intento espera un cambio ACL o `RELOAD_SAFETY_INTERVAL_SECONDS` |
| `WARNING: malformed line in <FILE> -alert`<br>`WARNING: invalid IP in <FILE> -alert` | A line of `uhm-auth.txt` is malformed. It is kept, and `uhmleases.sh` aborts on it | Una línea de `uhm-auth.txt` está mal formada. Se conserva y `uhmleases.sh` aborta por ella |
| `WARNING: cannot normalize <FILE> -alert`<br>`WARNING: cannot rebuild blockdhcp.txt -alert`<br>`WARNING: cannot replace blockdhcp.txt -alert`<br>`WARNING: cannot sort uhm-auth.txt -alert`<br>`WARNING: cannot replace uhm-auth.txt -alert`<br>`WARNING: cannot write uhm-auth.txt -alert`<br>`WARNING: cannot set uhm-auth.txt permissions -alert` | An ACL list cannot be written. Check free space, a read-only mount or the immutable attribute (`lsattr`, `chattr -i`). The next cycle retries | No se puede escribir una lista ACL. Revise espacio libre, montaje de solo lectura o el atributo inmutable (`lsattr`, `chattr -i`). El siguiente ciclo reintenta |
| `WARNING: cannot stage uhm-auth.txt -alert`<br>`WARNING: cannot prepare lease removals -alert`<br>`WARNING: cannot queue lease removal <MAC> -alert`<br>`WARNING: cannot prepare lease removal publication -alert`<br>`WARNING: cannot publish lease removals -alert` | Expired authorizations cannot be released. The MACs stay queued and the next cycle retries. Same checks as above | No se pueden liberar autorizaciones vencidas. Las MAC quedan en cola y el siguiente ciclo reintenta. Mismas revisiones que arriba |
| `WARNING: move away the uhm-auth.txt directory -alert`<br>`WARNING: cannot recover expired authorizations -alert` | An interrupted expiry update cannot be recovered. The cycle ends | No se puede recuperar una actualización de vencimientos interrumpida. El ciclo termina |
| `WARNING: <MAC> invalid ACL expiry -alert` | An entry of `uhm-auth.txt` has an invalid expiry time | Una entrada de `uhm-auth.txt` tiene un vencimiento inválido |
| `WARNING: bad MAC '<MAC>' -alert` | UniFi returned a malformed MAC to revoke | UniFi devolvió una MAC mal formada para revocar |
| `WARNING: No kick: <MAC> in mac-*.txt -alert` | A managed MAC appeared in the kick list. It is not disconnected | Una MAC gestionada apareció en la lista de desconexión. No se desconecta |

#### Client arrival cycle

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      LogView columns, oldest first. A new client enters grace, changes <code>uhm-grace.txt</code> and triggers the reload chain. The example assumes no grace expiration or voucher authorization during this cycle. Client identifiers, dates and totals are placeholders; times illustrate the order. <code>uhmd cycle end</code> closes the cycle, not the daemon process.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Columnas de LogView, del registro más antiguo al más reciente. Un cliente nuevo entra en gracia, cambia <code>uhm-grace.txt</code> y provoca la cadena de recarga. El ejemplo supone que no hay expiraciones de gracia ni autorizaciones con voucher durante este ciclo. Los identificadores, la fecha y los totales son placeholders; las horas ilustran el orden. <code>uhmd cycle end</code> cierra el ciclo, no el proceso del demonio.
    </td>
  </tr>
</table>

```text
<DATE> 09:00:00	INFO	uhmd cycle start
<DATE> 09:00:00	INFO	new client <CLIENT_MAC> <CLIENT_IP> -> grace
<DATE> 09:00:00	INFO	added 1 new client(s) to uhm-grace
<DATE> 09:00:03	INFO	uhm-grace.txt changed
<DATE> 09:00:03	INFO	invoking /etc/uhm/core/uhmreload.sh
<DATE> 09:00:03	INFO	uhmreload start...
<DATE> 09:00:04	INFO	uhmleases start...
<DATE> 09:00:10	INFO	blockdhcp=112|limited=99|unlimited=35|hotspot=18|grace=14
<DATE> 09:00:10	INFO	uhmleases done
<DATE> 09:00:11	INFO	uhmiptables start...
<DATE> 09:00:21	INFO	uhmiptables done
<DATE> 09:00:21	INFO	uhmreload done
<DATE> 09:00:21	INFO	vouchers=4|auth=18|grace=14|newauth=0|revoked=0
<DATE> 09:00:21	INFO	uhmd cycle end
```

> When no client connects, no voucher is redeemed, and no grace entry expires, the log between two cycles is simply empty -- nothing is written.
>
> Cuando no hay cliente conectado, ningún voucher canjeado, ni ninguna entrada de gracia expirada, el log entre dos ciclos queda simplemente vacío: no se escribe nada.

#### Reload failure and backoff

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      If <code>UHM_RELOAD</code> fails, times out or is missing, <code>uhmd</code> logs the failure and updates the last-reload timestamp. Without new ACL changes, it waits for <code>RELOAD_SAFETY_INTERVAL_SECONDS</code> (default 3600 seconds) before another attempt. A new ACL change or pending managed-MAC-list change can trigger an earlier reload, including the next cycle. <code>uhmalert.sh</code> applies its connectivity exclusions and consecutive-message suppression to the shared log; a generic warning or error is not guaranteed a separate push notification on every repetition.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Si <code>UHM_RELOAD</code> falla, vence su tiempo o está ausente, <code>uhmd</code> registra el fallo y actualiza la marca temporal de recarga. Sin nuevos cambios ACL, espera <code>RELOAD_SAFETY_INTERVAL_SECONDS</code> (3600 segundos por defecto) antes de otro intento. Un cambio ACL nuevo o un cambio pendiente en las listas MAC gestionadas puede adelantar la recarga, incluso al siguiente ciclo. <code>uhmalert.sh</code> aplica sus exclusiones de conectividad y supresión de mensajes consecutivos al registro compartido; cada repetición de una advertencia o error genérico no garantiza una notificación push independiente.
    </td>
  </tr>
</table>


#### Cycle summary counters

| Field | Type | Description | Descripción |
|---|---|---|---|
| `vouchers` | total | Vouchers currently in UniFi (`stat/voucher`) | Vouchers presentes en UniFi |
| `auth` | total | MACs in `uhm-auth.txt` at end of cycle | MACs en `uhm-auth.txt` al final del ciclo |
| `grace` | total | MACs in `uhm-grace.txt` at end of cycle | MACs en `uhm-grace.txt` al final del ciclo |
| `newauth` | delta | MACs processed by the sessions step this cycle: new promotions to `uhm-auth.txt` **and** voucher renewals of MACs already in it (only new promotions get kicked — see the kick step in Daemon Cycle) | MACs procesadas por el paso de sesiones en este ciclo: promociones nuevas a `uhm-auth.txt` **y** renovaciones de voucher de MACs ya presentes en él (solo las promociones nuevas reciben kick — ver el paso kick en Daemon Cycle) |
| `revoked` | delta | MACs removed from `uhm-auth.txt` this cycle (`authorized=false` in UniFi) | MACs eliminadas de `uhm-auth.txt` en este ciclo |

#### uhmleases output

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Written to <code>/var/log/uhm.log</code> (unified log). Only real state changes on <code>uhm-grace.txt</code> are logged: a MAC added on first contact, one expired to <code>blockdhcp.txt</code> after <code>BLOCKDHCP_GRACE_SECONDS</code>, or one removed by the duplicate guard when found in another ACL list. Entries that are simply preserved during their grace period produce no output — nothing to log means nothing changed.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Se escribe en <code>/var/log/uhm.log</code> (log unificado). Solo se registran cambios reales de estado sobre <code>uhm-grace.txt</code>: una MAC agregada al primer contacto, una expirada a <code>blockdhcp.txt</code> tras <code>BLOCKDHCP_GRACE_SECONDS</code>, o una removida por la guarda de duplicados al encontrarse en otra lista ACL. Las entradas que simplemente se preservan durante su período de gracia no producen ninguna salida — nada que registrar significa que nada cambió.
    </td>
  </tr>
</table>

```text
2026-07-01 06:47:36 INFO: 02:00:00:aa:bb:11 expired (age=43346s) -> blockdhcp
2026-07-01 06:47:36 INFO: queued removal for 02:00:00:aa:bb:11
```

#### UniFi controller access log

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Separate from <code>/var/log/uhm.log</code>. UniFi OS Server runs inside a Podman container (<code>uosserver</code>), so its own portal access log lives at <code>/data/unifi/logs/access.log</code> <strong>inside that container</strong>, not on the host. Useful to confirm whether a client's captive-portal probe actually reached the AP's native redirect (look for <code>ap=</code>, <code>id=</code>, <code>ssid=</code> in the URL — their absence means the hit didn't come from the AP redirect). It's a binary-ish log file, so use <code>grep -a</code>.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Distinto de <code>/var/log/uhm.log</code>. UniFi OS Server corre dentro de un contenedor Podman (<code>uosserver</code>), así que su propio log de acceso al portal vive en <code>/data/unifi/logs/access.log</code> <strong>dentro de ese contenedor</strong>, no en el host. Útil para confirmar si el sondeo de portal cautivo de un cliente realmente llegó al redirect nativo del AP (busque <code>ap=</code>, <code>id=</code>, <code>ssid=</code> en la URL — su ausencia significa que el hit no vino del redirect del AP). Es un archivo de log cuasi-binario, use <code>grep -a</code>.
    </td>
  </tr>
</table>

```bash
# Tail live, filtering only captive-portal hits (/guest/)
sudo -u uosserver podman exec uosserver tail -f /data/unifi/logs/access.log \
    | grep --line-buffered -a "/guest/"

# Example line this produces (ap=, id= and ssid= present = AP redirect worked):
# [2026-07-04T15:02:33,854-05:00] [ 192.0.2.231 -> portal-demo ] GET 200 3ms \
#   /guest/s/default/?ap=02:00:00:aa:bb:12&id=02:00:00:aa:bb:13&t=1783195353&url=http://netcts.cdn-apple.com%2F&ssid=EXAMPLE_SSID

# Search the full history for a specific client MAC (not IP — IPs rotate every DHCP renewal)
sudo -u uosserver podman exec uosserver grep -a "id=02:00:00:aa:bb:13" /data/unifi/logs/access.log

# Confirm the portal itself is reachable and serving (run from the gateway host)
sudo -u uosserver podman exec uosserver curl -v http://192.168.0.10:8880/guest/s/default/
```

### DHCP and firewall coordination

| Aspect | Description | Descripción |
|---|---|---|
| **Synchronization** | `UHM` depends on correct synchronization between UniFi Network, the DHCP server, and the user-maintained firewall script. It is not guaranteed to work on every Linux system. | `UHM` depende de la correcta sincronización entre UniFi Network, el servidor DHCP y el script firewall que mantiene el usuario. No se garantiza su funcionamiento en todos los sistemas Linux. |
| **Lease queue** | The script queues lease removals for MACs it manages (via `uhm-queue.txt`). Actual removal is performed by `uhmleases.sh` during its safe DHCP stop→modify→start cycle. Leases for hotspot MACs are short-lived by design. `uhm-queue.txt`'s path comes from the `UHM_QUEUE` config variable; it is an internal working file consumed by both scripts, not an ACL — do not edit its contents manually. | El script encola remociones de leases para los MACs que gestiona (vía `uhm-queue.txt`). La remoción real la ejecuta `uhmleases.sh` durante su ciclo seguro de detener→modificar→arrancar DHCP. Los leases para MACs del hotspot son de corta vida por diseño. La ruta de `uhm-queue.txt` la fija la variable de configuración `UHM_QUEUE`; es un archivo de trabajo interno que consumen ambos scripts, no una ACL — no debe editarse su contenido manualmente. |
| **Firewall scope** | Both `uhm-grace.txt` and `uhm-auth.txt` clients must be reachable via your DHCP server. Only `uhm-auth.txt` clients should be granted full Internet by your firewall; grace-period clients (`macgrace` ipset) should only reach the captive portal ports. | Los clientes de `uhm-grace.txt` y `uhm-auth.txt` deben ser alcanzables por su servidor DHCP. Solo `uhm-auth.txt` debe tener Internet completo vía firewall; los clientes en período de gracia (ipset `macgrace`) solo deben llegar a los puertos del portal cautivo. |
| **ping-check** | `ping-check true` is enabled by default in the `pydhcpd.conf` generated by `uhmleases.sh`, along with `ping-timeout` (default `1`s, controlled via `PING_TIMEOUT_SECONDS` in `pydhcp.env`). The daemon pings each IP before an OFFER to detect conflicts. In environments with strict ICMP firewall rules the ping will always time out silently and have no effect. Set `PING_CHECK_ENABLED=false` in `pydhcp.env` to disable it. | `ping-check true` está activado por defecto en el `pydhcpd.conf` generado por `uhmleases.sh`, junto con `ping-timeout` (default `1`s, controlado via `PING_TIMEOUT_SECONDS` en `pydhcp.env`). El demonio hace ping a cada IP antes del OFFER para detectar conflictos. En entornos con reglas de firewall estrictas que bloquean ICMP el ping siempre expirará sin efecto. Establezca `PING_CHECK_ENABLED=false` en `pydhcp.env` para desactivarlo. |

### WPAD/PAC integration

| Aspect | Description | Descripción |
|---|---|---|
| **WPAD/PAC** | `uhmleases.sh` reads `WPAD_ENABLED` and `WPAD_PORT` from `pydhcp.env`. When enabled, it fetches `http://SERVER_IP:WPAD_PORT/wpad.pac`, bypassing HTTP proxies, with a five-second timeout. A complete download with HTTP `200` activates both `option wpad` lines. A failed probe logs a `WARNING` and leaves both lines commented. | `uhmleases.sh` lee `WPAD_ENABLED` y `WPAD_PORT` de `pydhcp.env`. Cuando está habilitado, consulta `http://SERVER_IP:WPAD_PORT/wpad.pac`, sin usar proxies HTTP, con cinco segundos de espera máxima. Una descarga completa con HTTP `200` activa ambas líneas `option wpad`. Una consulta fallida registra un `WARNING` y deja ambas líneas comentadas. |
| **PAC generation** | PyDHCP owns the Apache VirtualHost and `/var/www/wpad/wpad.pac`. Its installer generates the PAC. LAN destinations use `isInNet` with `SERV_SUBNET` and `SERV_MASK`. Local names and loopback use direct connections. UHM rebuilds the DHCP configuration using the existing PAC URL. | PyDHCP administra el VirtualHost de Apache y `/var/www/wpad/wpad.pac`. Su instalador genera el PAC. Los destinos LAN utilizan `isInNet` con `SERV_SUBNET` y `SERV_MASK`. Los nombres locales y loopback utilizan conexiones directas. UHM reconstruye la configuración DHCP utilizando la URL del PAC existente. |
| **WPAD/PAC scope** | `pydhcpd` sends the configured WPAD URL in DHCP replies, including replies to `mac-unlimited` clients. `fw/uhmiptables.sh` blocks unlimited clients from the PAC port, and from the proxy port with `SQUID=on`. With `SQUID=off`, limited and hotspot clients get a reset on the PAC port, so browsers fall back to direct access. | `pydhcpd` envía la URL WPAD configurada en las respuestas DHCP, incluyendo respuestas a clientes `mac-unlimited`. `fw/uhmiptables.sh` bloquea a los clientes unlimited el puerto PAC, y el del proxy con `SQUID=on`. Con `SQUID=off`, los clientes limited y hotspot reciben un reset en el puerto PAC, así que los navegadores pasan a acceso directo. |

### Preventive guards

| Aspect | Description | Descripción |
|---|---|---|
| **Preventive guards** | Checked unconditionally, every run, regardless of whether anything is actually wrong. Cheap when the scenario they guard against never happens (the normal case); their fallback behavior only activates *if* it does. Different in kind from reactive recovery (backup-config restore in `uhmleases`, the reload-failure backoff in `uhmd`) -- those only run *after* a failure is already detected, to recover from it. The guards below exist so a rare or unproven scenario degrades gracefully instead of cascading into a bigger failure (an aborted reload, a wrongly-promoted MAC, a silently corrupted ACL file). | Se revisan sin condición, en cada corrida, sin importar si realmente hay algo mal. No cuestan nada cuando el escenario que protegen nunca ocurre (el caso normal); su comportamiento de fallback solo se activa *si* ocurre. Son de otra naturaleza que la recuperación reactiva (restauración de config de respaldo en `uhmleases`, el backoff por fallo de reload en `uhmd`) -- esas solo corren *después* de que ya se detectó un fallo, para recuperarse de él. Las guardas de abajo existen para que un escenario raro o no comprobado degrade con gracia en vez de encadenar una falla mayor (un reload abortado, una MAC promovida por error, un archivo ACL corrompido en silencio). |
| **Voucher hostname length cap** | `uhmd.sh` checks whether `guestN-<voucher_code>` would exceed 63 chars (the limit `uhmleases.sh` enforces on `uhm-auth.txt`) before writing it. `voucher_code` comes from UniFi's API with no length guarantee from our side -- no known UniFi version has ever been observed returning one long enough to trigger this (real codes are short and numeric), but nothing rules it out for good. If it ever happened without this guard, the oversized line would abort normalization for the *entire* `uhm-auth.txt` file, not just that one client. With the guard, the voucher code is simply omitted from that one hostname (kept as plain `guestN`) and an `INFO` is logged -- everything else proceeds normally. | `uhmd.sh` revisa si `guestN-<voucher_code>` superaría los 63 caracteres (el límite que `uhmleases.sh` exige en `uhm-auth.txt`) antes de escribirlo. `voucher_code` viene de la API de UniFi sin garantía de longitud de nuestro lado -- no se ha observado ninguna versión de UniFi que devuelva uno lo bastante largo como para disparar esto (los códigos reales son cortos y numéricos), pero nada lo descarta para siempre. Si pasara sin esta guarda, la línea de más de 63 caracteres abortaría la normalización de *todo* `uhm-auth.txt`, no solo la de ese cliente. Con la guarda, el código simplemente se omite de ese hostname puntual (queda como `guestN` plano) y se registra un `INFO` -- todo lo demás sigue normal. |
| **Managed MAC live check** | `uhmd.sh` reads `mac-*.txt` fresh from disk each time it processes sessions, kicks or new leases -- guards against a stale or externally-granted UniFi guest session ever promoting a `mac-*.txt` device into `uhm-auth.txt`. In normal operation this never fires (managed devices don't go through the voucher flow at all); it only matters the day a residual session, a manual UniFi authorization, or a voucher redeemed before the device was added to `mac-*.txt` would otherwise slip through. | `uhmd.sh` lee `mac-*.txt` del disco cada vez que procesa sesiones, expulsiones o nuevas concesiones -- protege contra que una sesión de invitado de UniFi residual o concedida por fuera alguna vez promueva a un dispositivo de `mac-*.txt` a `uhm-auth.txt`. En operación normal nunca se activa (los dispositivos gestionados ni pasan por el flujo de voucher); solo importa el día que una sesión residual, una autorización manual en UniFi, o un voucher canjeado antes de agregar el dispositivo a `mac-*.txt` se colarían si no estuviera. |
| **`serviceswatch.sh` reload-in-progress check** | Before declaring `pydhcpd` OFFLINE, `serviceswatch.sh` checks whether a reload is in progress. Each reload stops and restarts `pydhcpd` for a few seconds. If the watchdog restarted it inside that window, the reload would abort. | Antes de declarar `pydhcpd` OFFLINE, `serviceswatch.sh` comprueba si hay una recarga en curso. Cada recarga detiene y reinicia `pydhcpd` durante unos segundos. Si el vigilante lo reiniciara en ese intervalo, la recarga abortaría. |
| **`mac-*.txt` IP range conflict check** | `uhmleases.sh` validates, on every reload, that no admin-picked `mac-*.txt` IP falls inside `UHM_INI_RANGE`-`UHM_END_RANGE` or the block-pool range. Never fires as long as `mac-*.txt` IPs are chosen outside both ranges (the documented, expected setup); it only matters the day a typo or a copy-pasted IP lands inside one, where it aborts the reload with a specific `ERROR:` instead of silently corrupting DHCP behavior for both the conflicting device and whoever else was assigned that same range. | `uhmleases.sh` valida, en cada reload, que ninguna IP de `mac-*.txt` elegida por el admin caiga dentro de `UHM_INI_RANGE`-`UHM_END_RANGE` ni del rango del pool de bloqueo. Nunca se activa mientras las IPs de `mac-*.txt` se elijan fuera de ambos rangos (la configuración esperada y documentada); solo importa el día que un typo o una IP copiada y pegada caiga dentro de uno, donde aborta el reload con un `ERROR:` puntual en vez de corromper en silencio el comportamiento DHCP tanto del dispositivo en conflicto como de quien más tuviera asignado ese mismo rango. |
| **ACL file-swap count checks** | The authorization expiry in `uhmd.sh` and the lease removal queue in `uhmleases.sh` both count entries before and after rewriting a file, and refuse to commit the swap (keep the original, log `INFO: ... not updated: ... count differs -skip`) if the counts don't reconcile with what was actually expired/removed. Never fires when the rewrite logic behaves as expected (the normal case, every cycle); it only matters the day a parsing edge case would otherwise silently drop entries during a file rewrite. | La expiración de autorizaciones en `uhmd.sh` y la cola de remoción de concesiones en `uhmleases.sh` cuentan entradas antes y después de reescribir un archivo, y se niegan a confirmar el cambio (conservan el original, registran `INFO: ... not updated: ... count differs -skip`) si los conteos no cuadran con lo que realmente se expiró/removió. Nunca se activa cuando la lógica de reescritura se comporta como se espera (el caso normal, en cada ciclo); solo importa el día que un caso límite de parseo, de no estar esto, descartaría entradas en silencio al reescribir un archivo. |

### Known Limitations

#### Mobile Device

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      These are platform and device limitations, not defects in this project.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Estas son limitaciones de plataforma y dispositivo, no defectos de este proyecto.
    </td>
  </tr>
</table>

| Limitation | Description | Limitación | Descripción |
|------------|------------|-----|-----|
| **WPAD not supported** | Android and iOS ignore DHCP option 252. The proxy must be configured manually on each device. | **WPAD no compatible** | Android e iOS ignoran la opción DHCP 252. El proxy debe configurarse manualmente en cada dispositivo. |
| **Captive portal probes** | Android probes `connectivitycheck.gstatic.com`; iOS probes `captive.apple.com`. If blocked or intercepted, the device reports *"connected without internet"* even when the proxy works. Whitelist these in Squid without auth. | **Sondas del portal cautivo** | Android sondea `connectivitycheck.gstatic.com`; iOS sondea `captive.apple.com`. Si están bloqueados o interceptados, el dispositivo reporta *"conectado sin internet"* aunque el proxy funcione. Agréguelos a la whitelist de Squid sin autenticación. |
| **App proxy bypass** | Most apps on Android and iOS bypass the system proxy and connect directly. Only browsers reliably honor a manual proxy. Without SSL bump, direct HTTPS traffic cannot be redirected. | **Apps que eluden el proxy** | La mayoría de las aplicaciones de Android e iOS eluden el proxy del sistema y se conectan directamente. Solo los navegadores suelen respetar un proxy manual. Sin inspección SSL (SSL bump), el tráfico HTTPS directo no se puede redirigir. |
| **MAC randomization** | Android 10+ and iOS 14+ randomize the MAC per network by default. A randomized MAC will never match an ACL entry and will appear as unauthorized on every connection. Users must disable MAC randomization for the SSID before connecting. | **Aleatorización de MAC** | Android 10+ e iOS 14+ aleatorizan la MAC por red por defecto. Una MAC aleatorizada nunca coincidirá con una entrada ACL y aparecerá como no autorizada en cada conexión. El usuario debe deshabilitar la aleatorización de MAC para el SSID antes de conectarse. |

#### Windows Connectivity

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      This behavior applies only to the optional proxy architecture used by <code>uhmiptables.sh</code> with <code>SQUID=on</code> (iptables HTTP redirection to Squid, optionally using PAC via DHCP Option 252). It is not a defect in this project.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Este comportamiento aplica únicamente a la arquitectura opcional con proxy usada por <code>uhmiptables.sh</code> con <code>SQUID=on</code> (redirección HTTP mediante iptables hacia Squid, opcionalmente usando PAC mediante la Opción 252 de DHCP). No es un defecto de este proyecto.
    </td>
  </tr>
</table>

| Limitation | Description | Limitación | Descripción |
|------------|------------|-------------|-------------|
| **Windows NCSI probe** | Windows periodically requests `http://www.msftconnecttest.com/connecttest.txt` to determine Internet connectivity. When HTTP traffic is transparently redirected to Squid (`REDIRECT 80 → 3129`), NCSI may receive an **HTTP 404** response after successful voucher authentication. This does not affect normal Internet access. | **Sonda NCSI de Windows** | Windows consulta periódicamente `http://www.msftconnecttest.com/connecttest.txt` para determinar la conectividad a Internet. Cuando el tráfico HTTP se redirige transparentemente hacia Squid (`REDIRECT 80 → 3129`), NCSI puede recibir una respuesta **HTTP 404** después de una autenticación exitosa mediante voucher. Esto no afecta el acceso normal a Internet. |

#### Access Control

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      This is a structural limitation of MAC-based classification, not a code defect — see mitigation below.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Esta es una limitación estructural de la clasificación basada en MAC, no un defecto de código — ver mitigación abajo.
    </td>
  </tr>
</table>

| Limitation | Description | Limitación | Descripción |
|------------|------------|-----|-----|
| **`mac-*.txt` IP range is administrator-defined, not a config variable** | The two reserved IP ranges come from separate files: `UHM_INI_RANGE`/`UHM_END_RANGE` in `uhm.env` for `uhm-auth.txt`, and `SERV_INI_RANGE_BLOCK`/`SERV_END_RANGE_BLOCK` in `pydhcp.env` for the pydhcp pool (`uhm-grace.txt`/`blockdhcp.txt`). `uhmsetup.sh` creates the `/etc/acl` directory. `uhmleases.sh` creates missing `mac-limited.txt` and `mac-unlimited.txt` as empty files with a `WARNING`. The administrator maintains their entries and picks their IPs manually, with no dedicated range enforced by `uhm.env` itself. `uhmleases.sh` validates this on every run: any `mac-*.txt` IP landing inside either reserved range aborts the reload with a specific `ERROR:` log line — see uhmleases above for examples — but the safest practice is keeping every `mac-*.txt` IP outside both ranges from the start. | **El rango de IP de `mac-*.txt` es decisión del administrador, no una variable de configuración** | Los dos rangos reservados proceden de archivos diferentes. `uhm.env` define `UHM_INI_RANGE`/`UHM_END_RANGE` para `uhm-auth.txt`. `pydhcp.env` define `SERV_INI_RANGE_BLOCK`/`SERV_END_RANGE_BLOCK` para el pool de pydhcp (`uhm-grace.txt`/`blockdhcp.txt`). `uhmsetup.sh` crea el directorio `/etc/acl`. `uhmleases.sh` crea `mac-limited.txt` y `mac-unlimited.txt` vacíos cuando faltan y registra un `WARNING`. El administrador mantiene sus entradas y elige sus IPs manualmente, sin rango dedicado impuesto por `uhm.env`. `uhmleases.sh` valida esto en cada corrida: cualquier IP de `mac-*.txt` que caiga dentro de alguno de los dos rangos reservados aborta el reload con una línea `ERROR:` puntual — ver uhmleases más arriba para ejemplos — pero lo más seguro es mantener siempre las IPs de `mac-*.txt` fuera de ambos rangos desde el principio. |
| **Indefinite MAC rotation bypasses grace→block promotion** | `uhm-grace.txt` classification is keyed exclusively by MAC address (see *MAC randomization* above). A client that presents a new MAC on each reconnection is treated as a brand-new client every time: it receives a fresh `BLOCKDHCP_GRACE_SECONDS` timer and never accumulates enough grace-period age to be promoted to `blockdhcp.txt`. `pydhcpd`'s own DHCP rate-limiting (keyed per-MAC) does not mitigate this — it throttles request volume from a single identity, not the number of distinct identities a client can present, so the pattern is unaffected by any per-MAC threshold. DHCP client-hostname (option 12) cannot serve as a secondary identity signal either: it is client-supplied, unauthenticated (trivially spoofable), and not always present in `pydhcpd.leases` to begin with. There is no way to correlate rotated MACs to the same physical device from `pydhcpd.leases` alone; that would require device fingerprinting at the AP/802.11 layer, outside the scope of a DHCP-lease-based tool. <br><br>**Impact is bounded by firewall scope, not eliminated**: the `macgrace` ipset only grants the captive-portal ports, and the UniFi AP answers its DNS queries — the same access any new, first-time client already receives — so rotating a MAC indefinitely does not grant more network access than a single legitimate connection would, *provided* the firewall opens no DNS for `macgrace`, as in `fw/uhmiptables.sh`, which has no DNS rule for that set. If a rule is added that accepts DNS from `macgrace` to any destination, grace-state clients gain an unrestricted DNS channel that can be used for DNS tunneling — combined with indefinite MAC rotation, this becomes a persistent internet bypass that never requires redeeming a voucher. The residual cost of MAC rotation even with the DNS rule restricted is operational, not a security bypass: `uhm-grace.txt`/`blockdhcp.txt` accumulate entries for MACs that are never reused, and each rotation consumes a DHCP pool lease. | **Rotación indefinida de MAC evade la promoción grace→block** | La clasificación en `uhm-grace.txt` se basa exclusivamente en la dirección MAC (ver *Aleatorización de MAC* arriba). Un cliente que presenta una MAC nueva en cada reconexión es tratado como cliente completamente nuevo cada vez: recibe un temporizador `BLOCKDHCP_GRACE_SECONDS` fresco y nunca acumula suficiente antigüedad en gracia como para ser promovido a `blockdhcp.txt`. El propio rate-limiting DHCP de `pydhcpd` (por MAC) no mitiga esto — limita el volumen de solicitudes de una sola identidad, no la cantidad de identidades distintas que un cliente puede presentar, así que el patrón no se ve afectado por ningún umbral por-MAC. El hostname DHCP (opción 12) tampoco puede servir como señal secundaria de identidad: lo provee el cliente, no está autenticado (trivialmente falsificable), y ni siquiera está siempre presente en `pydhcpd.leases`. No hay forma de correlacionar MACs rotadas con el mismo dispositivo físico solo desde `pydhcpd.leases`; eso requeriría fingerprinting de dispositivo a nivel de AP/802.11, fuera del alcance de una herramienta basada en leases DHCP. <br><br>**El impacto está acotado por el alcance del firewall, no eliminado**: el ipset `macgrace` solo otorga los puertos del portal cautivo, y el AP de UniFi responde sus consultas DNS — el mismo acceso que ya recibe cualquier cliente nuevo de primera vez — así que rotar la MAC indefinidamente no otorga más acceso de red del que ya tendría una sola conexión legítima, *siempre que* el firewall no abra DNS para `macgrace`, como en `fw/uhmiptables.sh`, que no tiene ninguna regla DNS para ese conjunto. Si se agrega una regla que acepte DNS desde `macgrace` hacia cualquier destino, los clientes en estado grace ganan un canal DNS sin restricción utilizable para DNS tunneling — combinado con rotación indefinida de MAC, esto se convierte en un bypass de internet persistente que nunca requiere canjear un voucher. El costo residual de la rotación de MAC incluso con la regla DNS restringida es operativo, no un bypass de seguridad: `uhm-grace.txt`/`blockdhcp.txt` acumulan entradas de MACs que nunca se reutilizan, y cada rotación consume un lease del pool DHCP. |

#### Voucher Lifecycle (UniFi API)

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      These are UniFi platform/API behaviors, not defects in this project.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Estos son comportamientos de la plataforma/API de UniFi, no defectos de este proyecto.
    </td>
  </tr>
</table>

| Limitation | Description | Limitación | Descripción |
|------------|------------|-----|-----|
| **`stat/guest` doesn't distinguish deleted vs. quota-exhausted vouchers** | When a voucher is deleted manually from the UniFi UI, `stat/guest` still retains session records tagged with that `voucher_code`, indistinguishable from a voucher whose quota simply ran out. Verified on 2026-11-03: manually deleting two vouchers removed their records from `stat/voucher`, but retained six sessions with `expired: false` in `stat/guest`. Three associated clients were still listed in `stat/sta` with `authorized: true`. A quota-exhausted voucher also remained absent from `stat/voucher` while retaining ten non-expired sessions. Session retention therefore does not identify the reason a voucher disappeared. Reported to UniFi: [community.ui.com/31faff3e](https://community.ui.com/questions/stat-guest-does-not-distinguish-manually-deleted-vouchers-from-quota-exhausted-vouchers/31faff3e-bade-4219-aa66-da8b26b73813). Mitigated in `uhmhotspot.sh` by **Revoke by voucher code** (action 4), which cleans `stat/guest`/`stat/sta` directly instead of relying on `stat/voucher` state. ToolView's **Authorized** report labels these sessions `NO-RECORD`: the voucher has no record left in `stat/voucher`, and the reason for its absence cannot be determined. | **`stat/guest` no distingue vouchers eliminados de vouchers con cuota agotada** | Cuando un voucher se elimina manualmente desde la UI de UniFi, `stat/guest` sigue reteniendo registros de sesión con ese `voucher_code`, indistinguibles de un voucher cuya cuota simplemente se agotó. Verificado el 2026-11-03: eliminar manualmente dos vouchers retiró sus registros de `stat/voucher`. Sin embargo, `stat/guest` conservó seis sesiones con `expired: false`. Tres clientes asociados seguían en `stat/sta` con `authorized: true`. Un voucher con cuota agotada también estaba ausente de `stat/voucher` y conservaba diez sesiones no expiradas. Por tanto, conservar sesiones no identifica el motivo de desaparición del voucher. Reportado a UniFi: [community.ui.com/31faff3e](https://community.ui.com/questions/stat-guest-does-not-distinguish-manually-deleted-vouchers-from-quota-exhausted-vouchers/31faff3e-bade-4219-aa66-da8b26b73813). Mitigado en `uhmhotspot.sh` mediante **Revoke by voucher code** (acción 4), que limpia `stat/guest`/`stat/sta` directamente sin depender del estado de `stat/voucher`. El reporte **Authorized** de ToolView etiqueta estas sesiones como `NO-RECORD`: el voucher ya no tiene registro en `stat/voucher` y el motivo de su ausencia no se puede determinar. |
| **Expired vouchers can remain in `stat/voucher`** | Verified on 2026-11-03: two vouchers remained in `stat/voucher` with `status: "EXPIRED"` and past `end_time` values. Each had eight uses out of a quota of ten, distinguishing time expiry from quota exhaustion. Both records disappeared after manual deletion. An absent voucher record alone therefore does not establish time expiry. ToolView's **Vouchers** report also includes codes from active `uhm-auth.txt` entries when absent from `stat/voucher`; their duration is shown as `Unavailable`. This label indicates missing duration data, not the reason for the voucher's absence. | **Los vouchers expirados pueden permanecer en `stat/voucher`** | Verificado el 2026-11-03: dos vouchers permanecían en `stat/voucher` con `status: "EXPIRED"` y `end_time` pasado. Cada uno tenía ocho usos de una cuota de diez. Esto distingue expiración por tiempo de cuota agotada. Ambos registros desaparecieron después de eliminarlos manualmente. La ausencia de un voucher, por sí sola, no demuestra expiración por tiempo. El reporte **Vouchers** de ToolView también incorpora códigos de entradas activas de `uhm-auth.txt` ausentes de `stat/voucher`. Su duración aparece como `Unavailable`. Esa etiqueta indica duración ausente, no el motivo de desaparición del voucher. |
| **`kick-sta` can fail with HTTP 400 right after a successful authorization** | The voucher redemption itself always succeeds independently of this: the client is already promoted to `uhm-auth.txt` with its fixed hotspot IP in step 8 (sessions), well before the kick in step 11. The `kick-sta` call is a best-effort convenience against the UniFi API (`cmd/stamgr`) to force the client to re-associate immediately with its new IP; if UniFi rejects that specific request with HTTP 400 (typically a race between the just-granted authorization and what `stat/sta` still reports for that MAC at that instant), the client simply keeps its old pool-range IP until its own DHCP renewal timer fires, and the client-facing symptom can be an HTTP 400/404 from UniFi's own captive-portal web layer while the browser tries to continue on the stale IP — a separate HTTP exchange from the `kick-sta` call, on a different endpoint, that just happens to surface around the same time. Nothing in this project's ACLs or firewall rules is at fault; the log line is written by the kick step in `uhmd.sh`, not by `uhmleases.sh`/`uhmiptables.sh`. Example from `/var/log/uhm.log`: `INFO: failed to kick 02:00:00:aa:bb:20 (HTTP 400) -skip`. The current code only logs the HTTP status code, not UniFi's response body, so the controller's exact rejection reason isn't recoverable from `uhm.log` alone. | **`kick-sta` puede fallar con HTTP 400 justo después de una autorización exitosa** | La redención del voucher en sí siempre tiene éxito de forma independiente a esto: el cliente ya quedó promovido a `uhm-auth.txt` con su IP fija de hotspot en el paso 8 (sessions), mucho antes de la expulsión del paso 11. La llamada a `kick-sta` es un intento de conveniencia (best-effort) contra la API de UniFi (`cmd/stamgr`) para forzar al cliente a reasociarse de inmediato con su nueva IP; si UniFi rechaza esa petición puntual con HTTP 400 (típicamente una condición de carrera entre la autorización recién otorgada y lo que `stat/sta` todavía reporta para ese MAC en ese instante), el cliente simplemente conserva su IP vieja del rango de pool hasta que su propio temporizador de renovación DHCP se cumpla, y el síntoma visible para el cliente puede ser un HTTP 400/404 de la propia capa web del portal cautivo de UniFi mientras el navegador intenta continuar con la IP vieja — un intercambio HTTP distinto al de `kick-sta`, sobre un endpoint diferente, que solo coincide en el tiempo. No hay ninguna falla en las ACLs ni en las reglas de firewall de este proyecto; la línea de log la escribe el paso de expulsión de `uhmd.sh`, no `uhmleases.sh`/`uhmiptables.sh`. Ejemplo de `/var/log/uhm.log`: `INFO: failed to kick 02:00:00:aa:bb:20 (HTTP 400) -skip`. El código actual solo registra el código HTTP, no el cuerpo de la respuesta de UniFi, así que el motivo exacto del rechazo del controlador no se puede recuperar solo con `uhm.log`. |

#### MongoDB - UniFi Controller Database

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      Both <code>unifi-os</code> and <code>classic</code> run MongoDB embedded (container, or subprocess of <code>unifi.service</code> on port 27117). The standalone <code>mongod.service</code> in <code>classic</code> is <b>disabled by default</b>. The issue below only occurs if that instance is shared with another application.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Tanto <code>unifi-os</code> como <code>classic</code> ejecutan MongoDB embebido (contenedor, o subproceso de <code>unifi.service</code> en el puerto 27117). La unidad independiente <code>mongod.service</code> de <code>classic</code> está <b>deshabilitada por defecto</b>. El problema descrito a continuación solo puede ocurrir si esa instancia se comparte con otra aplicación.
    </td>
  </tr>
</table>

| Issue | Description | Problema | Descripción |
|-------|----------|-------------|-------------|
| **MongoDB cannot write to its data directory** | Clients cannot reach the captive portal. MongoDB logs (`sudo journalctl -u mongod -f`) show `code=dumped`, `status=6/ABRT`, `code=exited`, or `status=14/n/a`, indicating that MongoDB cannot write to its data directory.<br><br>**Fix:**<br>`systemctl stop mongod`<br>`chown mongodb:mongodb /var/lib/mongodb/WiredTiger.turtle`<br>`chown mongodb:mongodb /var/lib/mongodb/WiredTiger.wt`<br>`chown -R mongodb:mongodb /var/lib/mongodb`<br>`systemctl start mongod`<br>Verify: `sudo systemctl status mongod` | **MongoDB no puede escribir en su directorio de datos** | Los clientes no pueden acceder al portal cautivo. Los registros de MongoDB (`sudo journalctl -u mongod -f`) muestran `code=dumped`, `status=6/ABRT`, `code=exited` o `status=14/n/a`, indicando que MongoDB no puede escribir en su directorio de datos.<br><br>**Solución:**<br>`systemctl stop mongod`<br>`chown mongodb:mongodb /var/lib/mongodb/WiredTiger.turtle`<br>`chown mongodb:mongodb /var/lib/mongodb/WiredTiger.wt`<br>`chown -R mongodb:mongodb /var/lib/mongodb`<br>`systemctl start mongod`<br>Verificar: `sudo systemctl status mongod` |

## ⚠️ WARNING: NETWORK ACCESS

---

<table>
  <tr>
    <td style="width: 50%; vertical-align: top;">
      This project is designed for use on a local network (LAN). It does not include the security hardening needed for direct exposure to the internet. If internet access is required, an on-demand tunnel is recommended instead of opening ports directly. This enables access when needed without leaving the server permanently exposed.
    </td>
    <td style="width: 50%; vertical-align: top;">
      Este proyecto está diseñado para usarse en una red local (LAN). No cuenta con las medidas de seguridad necesarias para exponerlo directamente a Internet. Si se requiere acceso desde Internet, se recomienda utilizar un túnel bajo demanda en lugar de abrir puertos directamente. Así, el acceso se habilita cuando hace falta y el servidor no queda expuesto permanentemente.
    </td>
  </tr>
</table>

**Optional tunnel:**
- [Cloudflare Tunnel with Zero Trust Recommended](https://raw.githubusercontent.com/maravento/vault/master/scripts/bash/cftunnel.sh)

## NOTICE

---

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <strong>This repository</strong>
      <ul>
        <li>May include third-party components.</li>
        <li>Does not accept Pull Requests. Changes must be proposed via Issues.</li>
        <li>This project does not support backward compatibility. New versions may require configuration changes or reinstallation.</li>
        <li>Adding custom tasks to the project's cron file is not recommended because each installation or update rewrites it.</li>
      </ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <strong>Este repositorio</strong>
      <ul>
        <li>Puede incluir componentes de terceros.</li>
        <li>No acepta Pull Requests. Los cambios deben proponerse mediante Issues.</li>
        <li>Este proyecto no soporta retrocompatibilidad. Las nuevas versiones pueden requerir cambios de configuración o una reinstalación.</li>
        <li>No se recomienda programar tareas propias en el cron del proyecto, ya que se reescribe en cada instalación o actualización.</li>
      </ul>
    </td>
  </tr>
</table>

## LIMITATIONS

---

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      <ul>
        <li>Follows a non-standard workflow. Published commits may be rewritten or removed without notice as part of the debugging and improvement process.</li>
      </ul>
    </td>
    <td style="width: 50%; vertical-align: top;">
      <ul>
        <li>Utiliza un flujo de trabajo no convencional. Los commits publicados pueden ser reescritos o eliminados sin previo aviso como parte del proceso de depuración y mejora.</li>
      </ul>
    </td>
  </tr>
</table>

## SPONSOR THIS PROJECT

---

[![Image](https://raw.githubusercontent.com/maravento/winexternal/master/img/maravento-paypal.png)](https://paypal.me/maravento)

## PROJECT LICENSES

---

<table width="100%">
  <tr>
    <td style="width: 50%; vertical-align: top;">
      This project uses a dual-licensing model to balance software freedom with content protection:
    </td>
    <td style="width: 50%; vertical-align: top;">
      Este proyecto utiliza un modelo de licencia dual para equilibrar la libertad del software con la protección del contenido:
    </td>
  </tr>
</table>

| Content | Licensed Under |
|---|---|
|Scripts, Binaries, Infrastructure|[![GPL-3.0](https://img.shields.io/badge/Open_Core-GPLv3-blue.svg?style=for-the-badge&labelWidth=120&logoWidth=20)](LICENSE)|
|RAG, Workers, Specialized Modules, Docs|[![CC](https://img.shields.io/badge/Core_Engine-CC_BY--NC--ND_4.0-lightgrey.svg?style=for-the-badge&labelWidth=120&logoWidth=20)](docs/LICENSE-CC-BY-NC-ND-4.0.md)|

## DISCLAIMER

---

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
