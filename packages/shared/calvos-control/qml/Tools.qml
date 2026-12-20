import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Pocknix.Ui

// CalvOS Control -- panel QML completo sobre AppWindow: servicios, sistema,
// mantenimiento y juegos/emulación. Toda accion privilegiada se delega en los
// CLIs de pocknix-tools / pocknix-snapshots / pocknix-base / pocknix-bsp-common.
AppWindow {
    id: app
    title: qsTr("CalvOS Control")

    readonly property string sshCli: "/usr/bin/pocknix-ssh"
    readonly property string shareCli: "/usr/bin/pocknix-share"
    readonly property string syncthingCli: "/usr/bin/pocknix-syncthing"
    readonly property string baseCli: "/usr/bin/pocknix-base"
    readonly property string rollbackCli: "/usr/bin/pocknix-rollback"
    readonly property string layerCli: "/usr/bin/pocknix-layer"
    readonly property string romsCli: "/usr/bin/pocknix-roms-init"
    readonly property string ablCli: "/usr/bin/pocknix-update-abl"
    readonly property string installerCli: "/usr/bin/pocknix-installer-gui"
    readonly property string profileFile: "/var/lib/pocknix/power-profile"

    property string homeDir: "/home/deck"

    // Servicios
    property bool sshOn: false
    property bool sshBusy: false
    property bool shareInstalled: false
    property bool shareOn: false
    property bool shareBusy: false
    property bool syncthingInstalled: false
    property bool syncthingOn: false
    property bool syncthingBusy: false
    property string syncthingId: ""
    property string servicesMessage: ""
    property string syncthingMessage: ""

    // Sistema
    property string hostname: ""
    property string model: ""
    property string profile: ""
    property string systemError: ""
    property bool systemLoading: true
    property string baseMode: ""
    property string baseStatus: ""
    property string baseError: ""

    // Mantenimiento
    property var snapshots: []
    property var internalSnapshots: []
    property bool internalAvailable: false
    property string snapshotsError: ""
    property string internalSnapshotsError: ""
    property string rollbackMessage: ""
    property bool rollbackBusy: false
    property string ablState: ""
    property string ablVersion: ""
    property string ablKit: ""
    property string ablError: ""
    property bool ablBusy: false

    // Juegos / emulacion
    property bool layerInstalled: false
    property bool layerBusy: false
    property string layerMessage: ""
    property bool deckstationAvailable: false
    property bool wprotonAvailable: false
    property var emulators: []
    property string emulatorsError: ""
    property bool makoBusy: false

    function statusValue(text, key) {
        const prefix = key + "="
        const lines = String(text || "").split(/\r?\n/)
        for (let i = 0; i < lines.length; ++i) {
            if (lines[i].indexOf(prefix) === 0)
                return lines[i].slice(prefix.length).trim()
        }
        return ""
    }

    function profileLabel(value) {
        switch (String(value || "").trim()) {
        case "alto":
        case "performance":
            return qsTr("Rendimiento")
        case "medio":
        case "balanced":
            return qsTr("Equilibrado")
        case "bajo":
        case "power-saver":
            return qsTr("Ahorro")
        default:
            return value && value.trim() ? value.trim() : qsTr("Desconocido")
        }
    }

    function baseModeLabel(value) {
        switch (String(value || "").trim()) {
        case "locked": return qsTr("Base bloqueada (recomendado)")
        case "rolling": return qsTr("Rolling (Arch Linux ARM)")
        default: return qsTr("Desconocido")
        }
    }

    function activeServices() {
        const list = []
        if (app.sshOn)
            list.push(qsTr("SSH"))
        if (app.shareOn)
            list.push(qsTr("Samba"))
        if (app.syncthingOn)
            list.push(qsTr("Syncthing"))
        return list.length ? list.join(", ") : qsTr("Ninguno")
    }

    function parseSnapshots(text) {
        const out = []
        const lines = String(text || "").split(/\r?\n/)
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim()
            if (!line || /^ID\s+/.test(line))
                continue
            const m = line.match(/^(\S+)\s+(\S+\s+\S+)\s+(\S+)\s+(\S+)\s*(.*)$/)
            if (!m) {
                out.push({ id: line, when: "", detail: line })
                continue
            }
            let detail = m[5] || ""
            if (m[4] === "yes")
                detail = detail ? detail + " · incluye kernel" : qsTr("incluye kernel")
            if (m[3] !== "yes")
                detail = detail ? detail + " · incompleto" : qsTr("incompleto")
            out.push({ id: m[1], when: m[2], detail: detail })
        }
        return out
    }

    function parseEmulators(text) {
        const out = []
        const lines = String(text || "").split(/\r?\n/)
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim()
            if (!line)
                continue
            const parts = line.split(/\t/)
            if (parts.length >= 2)
                out.push({ name: parts[0], label: parts[1] })
            else
                out.push({ name: parts[0], label: parts[0] })
        }
        return out
    }

    function ablLabel() {
        switch (app.ablState) {
        case "differs":
        case "mixed":
            return qsTr("Bootloader: actualizar a %1").arg(app.ablVersion || "?")
        case "uptodate":
            return qsTr("Bootloader al día (%1)").arg(app.ablVersion || "?")
        case "gptrepair":
            return qsTr("Reparar tabla e instalar bootloader %1").arg(app.ablVersion || "?")
        default:
            return ""
        }
    }

    function refreshSshStatus() {
        if (!sshStatusJob.running)
            sshStatusJob.start([app.sshCli, "status"])
    }
    function refreshShareStatus() {
        if (!shareStatusJob.running)
            shareStatusJob.start([app.shareCli, "status"])
    }
    function refreshSyncthingStatus() {
        if (!syncthingStatusJob.running)
            syncthingStatusJob.start([app.syncthingCli, "status"])
    }
    function refreshServices() {
        refreshSshStatus()
        refreshShareStatus()
        refreshSyncthingStatus()
    }

    function toggleSsh() {
        if (sshJob.running) return
        const next = !app.sshOn
        sshJob.previous = app.sshOn
        sshJob.desired = next
        app.sshOn = next
        app.sshBusy = true
        app.servicesMessage = ""
        sshJob.start([app.sshCli, next ? "on" : "off"], { root: true })
    }
    function toggleShare() {
        if (shareInstallJob.running || shareJob.running) return
        if (!app.shareInstalled) { installShare(); return }
        const next = !app.shareOn
        shareJob.previous = app.shareOn
        shareJob.desired = next
        app.shareOn = next
        app.shareBusy = true
        app.servicesMessage = ""
        shareJob.start([app.shareCli, next ? "on" : "off"], { root: true })
    }
    function installShare() {
        if (app.shareInstalled || shareInstallJob.running || shareJob.running) return
        shareInstallJob.previous = false
        shareJob.previous = false
        shareJob.desired = true
        app.shareOn = true
        app.shareBusy = true
        app.servicesMessage = ""
        shareInstallJob.start([app.shareCli, "install"], { root: true })
    }
    function toggleSyncthing() {
        if (syncthingInstallJob.running || syncthingJob.running) return
        if (!app.syncthingInstalled) { installSyncthing(); return }
        const next = !app.syncthingOn
        syncthingJob.previous = app.syncthingOn
        syncthingJob.desired = next
        app.syncthingOn = next
        app.syncthingBusy = true
        app.syncthingMessage = ""
        syncthingJob.start([app.syncthingCli, next ? "on" : "off"], { root: true })
    }
    function installSyncthing() {
        if (app.syncthingInstalled || syncthingInstallJob.running || syncthingJob.running) return
        syncthingInstallJob.previous = false
        syncthingJob.previous = false
        syncthingJob.desired = true
        app.syncthingOn = true
        app.syncthingBusy = true
        app.syncthingMessage = ""
        syncthingInstallJob.start([app.syncthingCli, "install"], { root: true })
    }
    function openSyncthing() {
        if (!syncthingOpenJob.running)
            syncthingOpenJob.start([app.syncthingCli, "open"])
    }

    function finishSystemRead() {
        app.systemLoading = hostJob.running || modelJob.running || profileJob.running
    }
    function refreshSystem() {
        app.systemError = ""
        if (!hostJob.running) hostJob.start(["hostname"])
        if (!modelJob.running) {
            modelJob.start(["sh", "-c",
                            "cat /sys/class/dmi/id/product_name 2>/dev/null || cat /proc/device-tree/model 2>/dev/null"])
        }
        if (!profileJob.running) profileJob.start(["cat", app.profileFile])
        app.systemLoading = hostJob.running || modelJob.running || profileJob.running
        if (!baseModeJob.running) {
            baseModeJob.start(["sh", "-c",
                "if grep -q '^\\[pocknix-base\\]' /etc/pacman.conf 2>/dev/null; then echo locked; " +
                "elif grep -q '^\\[core\\]' /etc/pacman.conf 2>/dev/null; then echo rolling; else echo unknown; fi"])
        }
        if (!baseStatusJob.running) baseStatusJob.start([app.baseCli, "status"])
    }

    function refreshSnapshots() {
        app.snapshotsError = ""
        if (!snapshotsJob.running) snapshotsJob.start([app.rollbackCli, "--list"])
        if (!internalCandidateJob.running) internalCandidateJob.start(["/bin/sh", "-c",
            ". /usr/lib/pocknix/device.conf 2>/dev/null; . /etc/pocknix/device.conf 2>/dev/null; " +
            "disk=\"${POCKNIX_INTERNAL_DISK:-/dev/sda}\"; lbl=\"${POCKNIX_ROOT_LABEL:-POCKNIX_ROOT}\"; " +
            "part=\"$(lsblk -rpno NAME,PARTLABEL \"$disk\" 2>/dev/null | awk -v l=\"$lbl\" '$2==l{print $1}' | head -1)\"; " +
            "[ -n \"$part\" ] || exit 1; " +
            "[ \"$(findmnt -no SOURCE / | sed 's/\\[.*//')\" != \"$part\" ] && echo yes || echo no"])
    }

    function refreshAbl() {
        app.ablError = ""
        if (!ablStatusJob.running) ablStatusJob.start([app.ablCli, "--status"], { root: true })
    }

    function refreshMaintenance() {
        refreshSnapshots()
        refreshAbl()
        refreshSystem()
    }

    function refreshLayer() {
        app.layerMessage = ""
        if (!layerStatusJob.running) layerStatusJob.start([app.layerCli, "status"])
    }
    function refreshEmulators() {
        app.emulatorsError = ""
        if (!emulatorsJob.running) emulatorsJob.start([app.romsCli, "--list"])
        if (!deckstationCheckJob.running)
            deckstationCheckJob.start(["/bin/sh", "-c",
                "[ -x /opt/deckstation/scripts/deckstation-setup.sh ] && echo yes || echo no"])
        if (!wprotonCheckJob.running)
            wprotonCheckJob.start(["/bin/sh", "-c", "[ -x /usr/bin/wproton ] && echo yes || echo no"])
    }
    function refreshGames() {
        refreshLayer()
        refreshEmulators()
    }

    function runTerminal(command, done) {
        if (terminalJob.running) {
            app.notice(qsTr("Terminal ocupado"), qsTr("Ya hay una tarea abierta en la terminal; ciérrala antes de abrir otra."))
            return
        }
        terminalJob.after = done || null
        terminalJob.start(["/usr/bin/konsole", "-e", "/bin/bash", "-c",
                           command + "; echo; read -rp 'Pulsa Intro para cerrar... '"], {})
    }

    function confirmBaseMode() {
        const target = app.baseMode === "locked" ? "rolling" : "locked"
        const text = target === "rolling"
            ? qsTr("Modo rolling NO recomendado.\n\nCambia la base de paquetes de CalvOS al Arch Linux ARM en vivo. Cualquier actualización puede romper Steam, gráficos o el arranque.\n\n¿Continuar? La confirmación final se pide en la terminal.")
            : qsTr("¿Volver a la base bloqueada de CalvOS?\n\nTodos los paquetes base vuelven al snapshot de CalvOS (incluidas bajadas de versión). Lo instalado en rolling puede bloquearlo; la terminal lo indicará.")
        app.ask({
            title: qsTr("Modo base"),
            text: text,
            confirmText: target === "rolling" ? qsTr("Continuar") : qsTr("Volver a locked"),
            danger: true,
            hold: true,
            yes: () => {
                app.runTerminal("pkexec " + app.baseCli + " " + target, () => app.refreshSystem())
            }
        })
    }

    function confirmRollback(id, internal, when) {
        if (app.rollbackBusy) return
        const scope = internal ? qsTr(" la instalación interna") : qsTr(" el sistema")
        app.ask({
            title: qsTr("Restaurar snapshot %1").arg(id),
            text: qsTr("¿Rollback de%1 al snapshot %2%3?\n\nSe deshace lo cambiado por esa actualización, incluido el kernel si formaba parte.\n/home (juegos, partidas) y los logs se conservan.%4")
                .arg(scope).arg(id).arg(when ? " (" + when + ")" : "")
                .arg(internal ? qsTr("\n\nSe aplicará la próxima vez que arranques desde la instalación interna.") : qsTr("\n\nLa consola debería reiniciarse después.")),
            confirmText: qsTr("Restaurar"),
            danger: true,
            hold: true,
            yes: () => {
                app.rollbackBusy = true
                app.rollbackMessage = ""
                rollbackJob.target = id
                rollbackJob.internal = internal
                const args = internal
                    ? [app.rollbackCli, "--internal", "--to", id, "--yes"]
                    : [app.rollbackCli, "--to", id, "--yes"]
                rollbackJob.start(args, { root: true })
            }
        })
    }

    function confirmLayer() {
        if (app.layerBusy || terminalJob.running) return
        const remove = app.layerInstalled
        const text = remove
            ? qsTr("¿Quitar la capa de emulación?\n\nSe desinstalan ES-DE, RetroArch y los emuladores. ROMs, BIOS, partidas y ajustes se conservan.\n\nCierra ES-DE y cualquier emulador antes. La terminal muestra el progreso.")
            : qsTr("¿Instalar la capa de emulación (ES-DE + emuladores)?\n\nEs una descarga grande y ejecuta una actualización completa del sistema. La terminal muestra el progreso.")
        app.ask({
            title: remove ? qsTr("Quitar emulación") : qsTr("Instalar emulación"),
            text: text,
            confirmText: remove ? qsTr("Quitar") : qsTr("Instalar"),
            danger: true,
            hold: true,
            yes: () => {
                const action = remove ? "remove" : "install"
                app.layerBusy = true
                app.layerMessage = ""
                app.runTerminal("pkexec " + app.layerCli + " " + action, () => {
                    app.layerBusy = false
                    app.refreshLayer()
                    app.refreshEmulators()
                })
            }
        })
    }

    function confirmDefaults(name, label) {
        const what = name === "all" ? qsTr("todos los emuladores") : label
        app.ask({
            title: qsTr("Restaurar ajustes por defecto"),
            text: qsTr("¿Restaurar los ajustes por defecto de %1?\n\nEl archivo actual se guarda como copia .bak-<fecha>. Juegos, partidas y perfiles de mando no se tocan.").arg(what),
            confirmText: qsTr("Restaurar"),
            danger: true,
            hold: false,
            yes: () => {
                if (!defaultsJob.running) {
                    defaultsJob.choice = name
                    defaultsJob.label = label
                    defaultsJob.start([app.romsCli, "--reset", name])
                }
            }
        })
    }

    function confirmAbl() {
        if (app.ablBusy || terminalJob.running) return
        const gpt = app.ablState === "gptrepair"
        const text = gpt
            ? qsTr("La tabla de particiones está dañada y hay que repararla antes de instalar el bootloader.\n\nSolo se reescribe la cabecera de 4 KB desde la copia de seguridad del propio disco; no se tocan particiones. Después se instala el bootloader (ABL) %1, reescribiendo ambos slots.\n\nMantén el dispositivo enchufado; confirmarás cada paso en la terminal.").arg(app.ablVersion)
            : qsTr("¿Reemplazar el bootloader (ABL) por la versión %1 que trae CalvOS?\n\nSe reescriben los dos slots del bootloader en el almacenamiento interno. Si se interrumpe, el dispositivo no arrancará y hará falta un PC para recuperarlo.\n\nMantén el dispositivo enchufado; el bootloader actual se respalda antes y se pedirá escribir FLASH en la terminal.").arg(app.ablVersion)
        app.ask({
            title: qsTr("Bootloader / ABL"),
            text: text,
            confirmText: qsTr("Continuar"),
            danger: true,
            hold: true,
            yes: () => {
                app.ablBusy = true
                app.ablError = ""
                app.runTerminal("pkexec " + app.ablCli, () => {
                    app.ablBusy = false
                    app.refreshAbl()
                })
            }
        })
    }

    function launchInstaller() {
        if (installerJob.running) return
        installerJob.start([app.installerCli])
    }

    function launchDeckstation() {
        if (!app.deckstationAvailable) {
            app.notice(qsTr("DeckStation"), qsTr("No se encontró /opt/deckstation/scripts/deckstation-setup.sh. ¿Está instalado deckstation-arm?"))
            return
        }
        app.ask({
            title: qsTr("Instalar DeckStation"),
            text: qsTr("Se instalará la base completa de DeckStation (ES-DE + ~30 emuladores ARM64 AppImage, ~1.5 GB) en /opt/deckstation.\n\nNecesita red y puede tardar. Se puede repetir sin miedo: lo que ya esté se omite."),
            confirmText: qsTr("Instalar"),
            danger: false,
            hold: false,
            yes: () => app.runTerminal("/opt/deckstation/scripts/deckstation-setup.sh", () => app.refreshEmulators())
        })
    }

    function launchWproton() {
        if (!app.wprotonAvailable) {
            app.notice(qsTr("WProton"), qsTr("WProton no está instalado (/usr/bin/wproton no existe)."))
            return
        }
        app.ask({
            title: qsTr("Configurar WProton"),
            text: qsTr("Se abrirá el asistente de primera puesta en marcha de WProton para elegir runner y ajustes básicos."),
            confirmText: qsTr("Abrir asistente"),
            danger: false,
            hold: false,
            yes: () => app.runTerminal("/usr/bin/wproton")
        })
    }

    function pickMakoDll() {
        if (app.makoBusy) return
        const startDir = (app.homeDir || "/home/deck") + "/Recibidos"
        app.makoBusy = true
        makoPickJob.start(["/usr/bin/kdialog", "--title", "CalvOS Control", "--getopenfilename", startDir, "*.dll"])
    }

    // ------------------------------------------------------------------ pages
    function pageAt(index) {
        return [servicesPage, systemPage, maintenancePage, gamesPage][index]
    }
    function currentPage() {
        return pageAt(currentIndex)
    }
    function setInitialFocus() {
        const page = currentPage()
        if (page && page.initialFocus)
            page.initialFocus()
    }
    function padNav(key) {
        const page = currentPage()
        const list = page && page.navTargets
            ? page.navTargets().filter(item => item.visible && item.enabled) : []
        if (list.length === 0) return
        const at = list.indexOf(activeFocusItem)
        let next = at < 0 ? 0 : at + ((key === Qt.Key_Right || key === Qt.Key_Down) ? 1 : -1)
        next = Math.max(0, Math.min(list.length - 1, next))
        list[next].forceActiveFocus()
    }
    function padPressed(key) {
        if (app.dialogOpen) {
            if (key === Qt.Key_Escape) app.closeDialog()
            return
        }
        if (key === Qt.Key_Escape) {
            if (app.currentIndex > 0) app.currentIndex--
            return
        }
        if (key === Qt.Key_PageUp) {
            app.currentIndex = Math.max(0, app.currentIndex - 1)
            return
        }
        if (key === Qt.Key_PageDown) {
            app.currentIndex = Math.min(app.tabPages.length - 1, app.currentIndex + 1)
            return
        }
        if (key === Qt.Key_Return) {
            const item = activeFocusItem
            if (item && item.clicked && item.enabled) item.clicked()
            return
        }
        if (key === Qt.Key_Left || key === Qt.Key_Right || key === Qt.Key_Up || key === Qt.Key_Down)
            padNav(key)
    }

    Component.onCompleted: {
        refreshServices()
        refreshSystem()
        refreshMaintenance()
        refreshGames()
        if (!homeJob.running)
            homeJob.start(["/bin/sh", "-c", "printf %s \"$HOME\""])
        Qt.callLater(setInitialFocus)
    }
    onCurrentIndexChanged: Qt.callLater(setInitialFocus)

    Connections {
        target: Pad
        function onPressed(key) { app.padPressed(key) }
    }

    // ------------------------------------------------------------------ jobs: servicios
    Job {
        id: sshStatusJob
        onFinished: code => {
            if (sshJob.running) return
            if (code !== 0) {
                app.servicesMessage = qsTr("No se pudo consultar el estado de SSH: %1").arg(error)
                return
            }
            app.sshOn = app.statusValue(output, "state") === "on"
            app.servicesMessage = ""
        }
    }
    Job {
        id: shareStatusJob
        onFinished: code => {
            if (shareJob.running || shareInstallJob.running) return
            if (code !== 0) {
                app.servicesMessage = qsTr("No se pudo consultar el estado de Samba: %1").arg(error)
                return
            }
            app.shareInstalled = app.statusValue(output, "installed") === "yes"
            app.shareOn = app.statusValue(output, "state") === "on"
            app.servicesMessage = ""
        }
    }
    Job {
        id: syncthingStatusJob
        onFinished: code => {
            if (syncthingJob.running || syncthingInstallJob.running) return
            if (code !== 0) {
                app.syncthingMessage = qsTr("No se pudo consultar el estado de Syncthing: %1").arg(error)
                return
            }
            app.syncthingInstalled = app.statusValue(output, "installed") === "yes"
            app.syncthingOn = app.statusValue(output, "state") === "on"
            app.syncthingId = app.statusValue(output, "id")
            app.syncthingMessage = ""
        }
    }
    Job {
        id: sshJob
        property bool previous: false
        property bool desired: false
        onFinished: code => {
            app.sshBusy = false
            if (code === 0) {
                app.sshOn = desired
                app.servicesMessage = ""
                app.toast(qsTr("SSH"), desired ? qsTr("Servicio activado") : qsTr("Servicio desactivado"))
            } else {
                app.sshOn = previous
                app.servicesMessage = qsTr("No se pudo cambiar SSH: %1").arg(error)
                app.notice(qsTr("No se pudo cambiar SSH"), error)
            }
            app.refreshSshStatus()
        }
    }
    Job {
        id: shareInstallJob
        property bool previous: false
        onFinished: code => {
            if (code !== 0) {
                app.shareBusy = false
                app.shareOn = previous
                app.servicesMessage = qsTr("No se pudo instalar Samba: %1").arg(error)
                app.notice(qsTr("No se pudo instalar Samba"), error)
                app.refreshShareStatus()
                return
            }
            app.shareInstalled = true
            shareJob.previous = previous
            shareJob.desired = true
            shareJob.start([app.shareCli, "on"], { root: true })
        }
    }
    Job {
        id: shareJob
        property bool previous: false
        property bool desired: false
        onFinished: code => {
            app.shareBusy = false
            if (code === 0) {
                app.shareOn = desired
                app.servicesMessage = ""
                app.toast(qsTr("Samba (SMB)"), desired ? qsTr("Servicio activado") : qsTr("Servicio desactivado"))
            } else {
                app.shareOn = previous
                app.servicesMessage = qsTr("No se pudo cambiar Samba: %1").arg(error)
                app.notice(qsTr("No se pudo cambiar Samba"), error)
            }
            app.refreshShareStatus()
        }
    }
    Job {
        id: syncthingInstallJob
        property bool previous: false
        onFinished: code => {
            if (code !== 0) {
                app.syncthingBusy = false
                app.syncthingOn = previous
                app.syncthingMessage = qsTr("No se pudo instalar Syncthing: %1").arg(error)
                app.notice(qsTr("No se pudo instalar Syncthing"), error)
                app.refreshSyncthingStatus()
                return
            }
            app.syncthingInstalled = true
            syncthingJob.previous = previous
            syncthingJob.desired = true
            syncthingJob.start([app.syncthingCli, "on"], { root: true })
        }
    }
    Job {
        id: syncthingJob
        property bool previous: false
        property bool desired: false
        onFinished: code => {
            app.syncthingBusy = false
            if (code === 0) {
                app.syncthingOn = desired
                app.syncthingMessage = ""
                app.toast(qsTr("Syncthing"), desired ? qsTr("Servicio activado") : qsTr("Servicio desactivado"))
            } else {
                app.syncthingOn = previous
                app.syncthingMessage = qsTr("No se pudo cambiar Syncthing: %1").arg(error)
                app.notice(qsTr("No se pudo cambiar Syncthing"), error)
            }
            app.refreshSyncthingStatus()
        }
    }
    Job {
        id: syncthingOpenJob
        onFinished: code => {
            if (code !== 0)
                app.syncthingMessage = qsTr("No se pudo abrir el panel de Syncthing: %1").arg(error)
        }
    }

    // ------------------------------------------------------------------ jobs: sistema/mantenimiento
    Job {
        id: homeJob
        onFinished: code => {
            if (code === 0 && output.trim() !== "")
                app.homeDir = output.trim()
        }
    }
    Job {
        id: hostJob
        onFinished: code => {
            app.hostname = code === 0 ? (output.trim() || qsTr("Desconocido")) : qsTr("No disponible")
            app.finishSystemRead()
        }
    }
    Job {
        id: modelJob
        onFinished: code => {
            app.model = code === 0 ? (output.trim() || qsTr("Desconocido")) : qsTr("No disponible")
            app.finishSystemRead()
        }
    }
    Job {
        id: profileJob
        onFinished: code => {
            if (code === 0) app.profile = output.trim()
            else {
                app.profile = ""
                app.systemError = qsTr("No se pudo leer el perfil de energía.")
            }
            app.finishSystemRead()
        }
    }
    Job {
        id: baseModeJob
        onFinished: code => {
            app.baseMode = code === 0 ? output.trim() : ""
            if (code !== 0) app.baseError = qsTr("No se pudo leer el modo base.")
        }
    }
    Job {
        id: baseStatusJob
        onFinished: code => {
            if (code === 0) {
                app.baseStatus = output.trim()
                app.baseError = ""
            } else {
                app.baseStatus = ""
                app.baseError = qsTr("No se pudo leer el estado de la base: %1").arg(error)
            }
        }
    }
    Job {
        id: snapshotsJob
        onFinished: code => {
            if (code === 0) {
                app.snapshots = app.parseSnapshots(output)
                app.snapshotsError = ""
            } else {
                app.snapshots = []
                app.snapshotsError = qsTr("No se pudieron leer los snapshots: %1").arg(error)
            }
        }
    }
    Job {
        id: internalCandidateJob
        onFinished: code => {
            if (code === 0 && output.trim() === "yes") {
                app.internalAvailable = true
                if (!internalSnapshotsJob.running)
                    internalSnapshotsJob.start([app.rollbackCli, "--internal", "--list"], { root: true })
            } else {
                app.internalAvailable = false
                app.internalSnapshots = []
            }
        }
    }
    Job {
        id: internalSnapshotsJob
        onFinished: code => {
            if (code === 0) {
                app.internalSnapshots = app.parseSnapshots(output)
                app.internalSnapshotsError = ""
            } else {
                app.internalSnapshots = []
                app.internalSnapshotsError = qsTr("No se pudieron leer los snapshots internos: %1").arg(error)
            }
        }
    }
    Job {
        id: rollbackJob
        property string target: ""
        property bool internal: false
        onFinished: code => {
            app.rollbackBusy = false
            if (code !== 0) {
                app.rollbackMessage = qsTr("Rollback fallido — no se cambió nada: %1").arg(error)
                app.notice(qsTr("Rollback fallido"), app.rollbackMessage)
                return
            }
            app.rollbackMessage = qsTr("Snapshot %1 restaurado.").arg(target)
            app.refreshSnapshots()
            if (internal) {
                app.notice(qsTr("Rollback completado"), qsTr("Instalación interna restaurada al snapshot %1.\nArrancará en ese estado la próxima vez que inicies desde el almacenamiento interno.").arg(target))
            } else {
                app.ask({
                    title: qsTr("Rollback completado"),
                    text: qsTr("Sistema restaurado al snapshot %1.\nUn reinicio completa el cambio.").arg(target),
                    confirmText: qsTr("Reiniciar ahora"),
                    cancelText: qsTr("Más tarde"),
                    yes: () => { if (!rebootJob.running) rebootJob.start(["/usr/bin/systemctl", "reboot"]) }
                })
            }
        }
    }
    Job {
        id: rebootJob
        onFinished: code => {
            if (code !== 0)
                app.notice(qsTr("Reinicio"), qsTr("No se pudo reiniciar automáticamente: %1").arg(error))
        }
    }
    Job {
        id: ablStatusJob
        onFinished: code => {
            if (code === 0) {
                app.ablState = app.statusValue(output, "state")
                app.ablVersion = app.statusValue(output, "shipped_version")
                app.ablKit = app.statusValue(output, "kit")
                app.ablError = ""
            } else {
                app.ablState = ""
                app.ablVersion = ""
                app.ablKit = ""
                app.ablError = qsTr("No se pudo consultar el bootloader: %1").arg(error)
            }
        }
    }
    Job {
        id: installerJob
        onFinished: code => {
            if (code !== 0)
                app.notice(qsTr("Instalador interno"), error)
        }
    }

    // ------------------------------------------------------------------ jobs: juegos/emulacion
    Job {
        id: layerStatusJob
        onFinished: code => {
            if (code === 0) {
                app.layerInstalled = app.statusValue(output, "installed") === "yes"
                app.layerMessage = ""
            } else {
                app.layerMessage = qsTr("No se pudo consultar la capa de emulación: %1").arg(error)
            }
        }
    }
    Job {
        id: emulatorsJob
        onFinished: code => {
            if (code === 0) {
                app.emulators = app.parseEmulators(output)
                app.emulatorsError = ""
            } else {
                // pocknix-roms-init no existe si la capa de emulación no está instalada:
                // igual que el menú clásico, no es un error mostrar una lista vacía.
                app.emulators = []
                app.emulatorsError = ""
            }
        }
    }
    Job {
        id: defaultsJob
        property string choice: ""
        property string label: ""
        onFinished: code => {
            if (code === 0)
                app.toast(qsTr("Ajustes por defecto"), qsTr("Restaurados: %1").arg(label || choice))
            else
                app.notice(qsTr("Restaurar ajustes"), error)
            app.refreshEmulators()
        }
    }
    Job {
        id: deckstationCheckJob
        onFinished: code => { app.deckstationAvailable = code === 0 && output.trim() === "yes" }
    }
    Job {
        id: wprotonCheckJob
        onFinished: code => { app.wprotonAvailable = code === 0 && output.trim() === "yes" }
    }
    Job {
        id: makoPickJob
        onFinished: code => {
            const src = output.trim()
            if (code !== 0 || src === "") {
                app.makoBusy = false
                if (code !== 0 && error)
                    app.notice(qsTr("Lossless.dll"), error)
                return
            }
            makoCopyJob.start(["/bin/sh", "-c",
                'd="$HOME/.local/share/Steam/steamapps/common/Lossless Scaling"; mkdir -p "$d" && cp -f -- "$1" "$d/Lossless.dll"',
                "sh", src])
        }
    }
    Job {
        id: makoCopyJob
        onFinished: code => {
            app.makoBusy = false
            if (code === 0)
                app.notice(qsTr("Lossless.dll"), qsTr("Instalado en ~/.local/share/Steam/steamapps/common/Lossless Scaling/Lossless.dll.\nReinicia Decky/Steam si estaba abierto."))
            else
                app.notice(qsTr("Lossless.dll"), error)
        }
    }
    Job {
        id: terminalJob
        property var after: null
        onFinished: code => {
            const cb = after
            after = null
            if (cb) cb(code)
        }
    }

    // ------------------------------------------------------------------ paginas
    TabPage {
        id: servicesPage
        title: qsTr("Servicios")
        icon: "network-server-symbolic"

        function initialFocus() { sshRow.forceActiveFocus() }
        function navTargets() {
            return [sshRow, shareRow, shareInstallBtn, syncthingRow,
                syncthingInstallBtn, syncthingOpenBtn]
        }
        onVisibleChanged: if (visible) app.refreshServices()

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Red y servicios")
            font.bold: true
            font.pointSize: Theme.titleFontSize
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Estado en directo de los servicios que usa CalvOS. Activa solo lo que necesites.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        SwitchRow {
            id: sshRow
            title: qsTr("SSH")
            description: qsTr("Terminal remoto (usuario deck)")
            checked: app.sshOn
            busy: app.sshBusy
            activeFocusOnTab: true
            border.width: activeFocus ? 2 : 1
            border.color: activeFocus ? Theme.accent : Theme.border
            StatusBadge {
                text: app.sshBusy ? qsTr("...") : app.sshOn ? qsTr("Activo") : qsTr("Inactivo")
                tone: app.sshOn ? "positive" : "neutral"
            }
            signal clicked()
            onClicked: app.toggleSsh()
            Keys.onReturnPressed: clicked()
            Keys.onSpacePressed: clicked()
            onToggled: clicked()
        }
        SwitchRow {
            id: shareRow
            title: qsTr("Compartir (SMB)")
            description: qsTr("Comparte archivos en tu red local con Samba")
            checked: app.shareOn
            busy: app.shareBusy
            activeFocusOnTab: true
            border.width: activeFocus ? 2 : 1
            border.color: activeFocus ? Theme.accent : Theme.border
            StatusBadge {
                text: app.shareBusy ? qsTr("...") : app.shareOn ? qsTr("Activo") : qsTr("Inactivo")
                tone: app.shareOn ? "positive" : "neutral"
            }
            signal clicked()
            onClicked: app.toggleShare()
            Keys.onReturnPressed: clicked()
            Keys.onSpacePressed: clicked()
            onToggled: clicked()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing
            Button {
                id: shareInstallBtn
                text: qsTr("Instalar y activar Samba")
                visible: !app.shareInstalled
                enabled: !app.shareBusy
                activeFocusOnTab: true
                onClicked: app.installShare()
            }
            QQC2.Label {
                Layout.fillWidth: true
                text: app.shareInstalled
                    ? qsTr("Samba está instalado.")
                    : qsTr("Samba no está instalado: se instalará al activarlo.")
                color: Theme.textMuted
                wrapMode: Text.WordWrap
            }
        }
        SwitchRow {
            id: syncthingRow
            title: qsTr("Syncthing")
            description: qsTr("Sincroniza partidas y archivos entre dispositivos")
            checked: app.syncthingOn
            busy: app.syncthingBusy
            activeFocusOnTab: true
            border.width: activeFocus ? 2 : 1
            border.color: activeFocus ? Theme.accent : Theme.border
            StatusBadge {
                text: app.syncthingBusy ? qsTr("...") : app.syncthingOn ? qsTr("Activo") : qsTr("Inactivo")
                tone: app.syncthingOn ? "positive" : "neutral"
            }
            signal clicked()
            onClicked: app.toggleSyncthing()
            Keys.onReturnPressed: clicked()
            Keys.onSpacePressed: clicked()
            onToggled: clicked()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing
            Button {
                id: syncthingInstallBtn
                text: qsTr("Instalar y activar Syncthing")
                visible: !app.syncthingInstalled
                enabled: !app.syncthingBusy
                activeFocusOnTab: true
                onClicked: app.installSyncthing()
            }
            Button {
                id: syncthingOpenBtn
                text: qsTr("Abrir panel")
                enabled: app.syncthingOn
                activeFocusOnTab: true
                onClicked: app.openSyncthing()
            }
            QQC2.Label {
                Layout.fillWidth: true
                text: app.syncthingId !== ""
                    ? qsTr("ID: %1").arg(app.syncthingId)
                    : qsTr("Actívalo para ver el ID del dispositivo.")
                color: Theme.textMuted
                wrapMode: Text.WordWrap
                elide: Text.ElideMiddle
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.syncthingMessage !== ""
            text: app.syncthingMessage
            color: Theme.negative
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.servicesMessage !== ""
            text: app.servicesMessage
            color: Theme.negative
            wrapMode: Text.WordWrap
        }
    }

    TabPage {
        id: systemPage
        title: qsTr("Sistema")
        icon: "system-run-symbolic"

        function initialFocus() { refreshSystemBtn.forceActiveFocus() }
        function navTargets() { return [refreshSystemBtn] }
        onVisibleChanged: if (visible) app.refreshSystem()

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Sistema")
            font.bold: true
            font.pointSize: Theme.titleFontSize
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Resumen del equipo y del estado base de CalvOS.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        Button {
            id: refreshSystemBtn
            text: qsTr("Actualizar")
            activeFocusOnTab: true
            onClicked: app.refreshSystem()
        }
        LoadState {
            loading: app.systemLoading
            error: app.systemError
            onRetry: app.refreshSystem()
        }
        ActionRow {
            title: qsTr("Equipo")
            description: app.hostname || qsTr("Leyendo...")
            QQC2.Label {
                Layout.fillWidth: true
                text: app.model || qsTr("Modelo desconocido")
                color: Theme.textMuted
                font.pointSize: Theme.smallFontSize
                wrapMode: Text.WordWrap
            }
        }
        ActionRow {
            title: qsTr("Perfil de energía")
            description: qsTr("Valor guardado por Pocknix")
            StatusBadge {
                text: app.profileLabel(app.profile)
                tone: app.profile === "alto" ? "accent"
                    : app.profile === "medio" ? "positive" : "neutral"
            }
        }
        ActionRow {
            title: qsTr("Servicios activos")
            description: app.activeServices()
            StatusBadge {
                text: app.sshOn || app.shareOn || app.syncthingOn ? qsTr("Activos") : qsTr("Ninguno")
                tone: app.sshOn || app.shareOn || app.syncthingOn ? "positive" : "neutral"
            }
        }
        ActionRow {
            title: qsTr("Base de paquetes")
            description: qsTr("Modo actual de pacman")
            StatusBadge {
                text: app.baseModeLabel(app.baseMode)
                tone: app.baseMode === "locked" ? "positive" : app.baseMode === "rolling" ? "accent" : "neutral"
            }
        }
        Rectangle {
            Layout.fillWidth: true
            visible: app.baseStatus !== "" || app.baseError !== ""
            implicitHeight: baseStatusColumn.implicitHeight + Theme.spacing * 2
            radius: Theme.radius
            color: Theme.surface
            border.width: 1
            border.color: Theme.border
            ColumnLayout {
                id: baseStatusColumn
                anchors.fill: parent
                anchors.margins: Theme.spacing
                spacing: Theme.smallSpacing
                QQC2.Label {
                    Layout.fillWidth: true
                    text: qsTr("Estado de la base")
                    font.bold: true
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    visible: app.baseError !== ""
                    text: app.baseError
                    color: Theme.negative
                    wrapMode: Text.WordWrap
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    visible: app.baseStatus !== ""
                    text: app.baseStatus
                    color: Theme.textMuted
                    font.family: "monospace"
                    font.pointSize: Theme.smallFontSize
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }

    TabPage {
        id: maintenancePage
        title: qsTr("Mantenimiento")
        icon: "system-software-update-symbolic"

        function initialFocus() { refreshMaintenanceBtn.forceActiveFocus() }
        function navTargets() { return [refreshMaintenanceBtn, baseModeBtn, installerBtn, ablBtn] }
        onVisibleChanged: if (visible) app.refreshMaintenance()

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Mantenimiento")
            font.bold: true
            font.pointSize: Theme.titleFontSize
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Snapshots, modo base, almacenamiento interno y bootloader. Las acciones con peligro piden confirmación.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        Button {
            id: refreshMaintenanceBtn
            text: qsTr("Actualizar")
            activeFocusOnTab: true
            onClicked: app.refreshMaintenance()
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Modo base de pacman")
            font.bold: true
            wrapMode: Text.WordWrap
        }
        ActionRow {
            title: qsTr("Base actual")
            description: app.baseError !== "" ? app.baseError : qsTr("Cambiar entre base bloqueada y rolling")
            StatusBadge {
                text: app.baseModeLabel(app.baseMode)
                tone: app.baseMode === "locked" ? "positive" : app.baseMode === "rolling" ? "accent" : "neutral"
            }
        }
        Button {
            id: baseModeBtn
            text: app.baseMode === "locked" ? qsTr("Cambiar a rolling (no recomendado)…")
                : app.baseMode === "rolling" ? qsTr("Volver a base bloqueada…")
                : qsTr("Modo base no disponible")
            enabled: app.baseMode === "locked" || app.baseMode === "rolling"
            activeFocusOnTab: true
            onClicked: app.confirmBaseMode()
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Snapshots del sistema")
            font.bold: true
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.snapshotsError !== ""
            text: app.snapshotsError
            color: Theme.negative
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.snapshots.length === 0 && app.snapshotsError === ""
            text: qsTr("No hay snapshots todavía. Se crean automáticamente antes de cada actualización.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: app.snapshots
            delegate: ActionRow {
                required property var modelData
                title: qsTr("Snapshot %1%2").arg(modelData.id).arg(modelData.when ? " · " + modelData.when : "")
                description: modelData.detail
                QQC2.Button {
                    text: qsTr("Restaurar")
                    enabled: !app.rollbackBusy
                    onClicked: app.confirmRollback(modelData.id, false, modelData.when)
                }
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.rollbackMessage !== ""
            text: app.rollbackMessage
            color: Theme.negative
            wrapMode: Text.WordWrap
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: app.internalAvailable
            text: qsTr("Snapshots de la instalación interna")
            font.bold: true
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.internalAvailable && app.internalSnapshotsError !== ""
            text: app.internalSnapshotsError
            color: Theme.negative
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: app.internalSnapshots
            delegate: ActionRow {
                required property var modelData
                visible: app.internalAvailable
                title: qsTr("Snapshot interno %1%2").arg(modelData.id).arg(modelData.when ? " · " + modelData.when : "")
                description: modelData.detail
                QQC2.Button {
                    text: qsTr("Restaurar")
                    enabled: !app.rollbackBusy
                    onClicked: app.confirmRollback(modelData.id, true, modelData.when)
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Instalación y bootloader")
            font.bold: true
            wrapMode: Text.WordWrap
        }
        ActionRow {
            title: qsTr("CalvOS en almacenamiento interno")
            description: qsTr("Instalar, actualizar o quitar la instalación interna")
            Button {
                id: installerBtn
                text: qsTr("Abrir instalador")
                enabled: !installerJob.running
                activeFocusOnTab: true
                onClicked: app.launchInstaller()
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.ablError !== ""
            text: app.ablError
            color: Theme.negative
            wrapMode: Text.WordWrap
        }
        ActionRow {
            visible: app.ablLabel() !== ""
            title: qsTr("Bootloader (ABL)")
            description: app.ablLabel()
            Button {
                id: ablBtn
                text: app.ablState === "gptrepair" ? qsTr("Reparar e instalar") : qsTr("Actualizar")
                visible: app.ablState !== "uptodate"
                enabled: !app.ablBusy
                activeFocusOnTab: true
                onClicked: app.confirmAbl()
            }
        }
    }

    TabPage {
        id: gamesPage
        title: qsTr("Juegos")
        icon: "applications-games-symbolic"

        function initialFocus() { refreshGamesBtn.forceActiveFocus() }
        function navTargets() {
            return [refreshGamesBtn, deckstationBtn, wprotonBtn, makoBtn, layerBtn]
        }
        onVisibleChanged: if (visible) app.refreshGames()

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Juegos y emulación")
            font.bold: true
            font.pointSize: Theme.titleFontSize
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Prepara DeckStation, WProton, MAKO y la capa de emulación. Las descargas y la instalación se muestran en una terminal.")
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }
        Button {
            id: refreshGamesBtn
            text: qsTr("Actualizar")
            activeFocusOnTab: true
            onClicked: app.refreshGames()
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Emulación")
            font.bold: true
            wrapMode: Text.WordWrap
        }
        ActionRow {
            title: qsTr("DeckStation")
            description: app.deckstationAvailable
                ? qsTr("ES-DE + emuladores ARM64 en /opt/deckstation")
                : qsTr("No encontrado: instala antes el paquete deckstation-arm")
            StatusBadge {
                text: app.deckstationAvailable ? qsTr("Disponible") : qsTr("No instalado")
                tone: app.deckstationAvailable ? "positive" : "neutral"
            }
            Button {
                id: deckstationBtn
                text: qsTr("Instalar base")
                enabled: app.deckstationAvailable
                onClicked: app.launchDeckstation()
            }
        }
        ActionRow {
            title: qsTr("Capa de emulación")
            description: app.layerMessage !== "" ? app.layerMessage
                : qsTr("ES-DE, RetroArch y emuladores (instalar o quitar)")
            StatusBadge {
                text: app.layerInstalled ? qsTr("Instalada") : qsTr("No instalada")
                tone: app.layerInstalled ? "positive" : "neutral"
            }
            Button {
                id: layerBtn
                text: app.layerInstalled ? qsTr("Quitar…") : qsTr("Instalar…")
                enabled: !app.layerBusy
                onClicked: app.confirmLayer()
            }
        }
        ActionRow {
            visible: app.emulators.length > 0
            title: qsTr("Ajustes de emuladores")
            description: qsTr("Restaurar los ajustes por defecto de un emulador o de todos")
            Button {
                text: qsTr("Todos")
                onClicked: app.confirmDefaults("all", qsTr("todos los emuladores"))
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: app.emulatorsError !== ""
            text: app.emulatorsError
            color: Theme.negative
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: app.emulators
            delegate: ActionRow {
                required property var modelData
                title: modelData.label
                description: modelData.name
                QQC2.Button {
                    text: qsTr("Restaurar")
                    onClicked: app.confirmDefaults(modelData.name, modelData.label)
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Juegos de Windows y frame generation")
            font.bold: true
            wrapMode: Text.WordWrap
        }
        ActionRow {
            title: qsTr("WProton")
            description: app.wprotonAvailable
                ? qsTr("Asistente de Proton/Wine para juegos de Windows")
                : qsTr("WProton no está instalado")
            StatusBadge {
                text: app.wprotonAvailable ? qsTr("Disponible") : qsTr("No instalado")
                tone: app.wprotonAvailable ? "positive" : "neutral"
            }
            Button {
                id: wprotonBtn
                text: qsTr("Abrir asistente")
                enabled: app.wprotonAvailable
                onClicked: app.launchWproton()
            }
        }
        ActionRow {
            title: qsTr("Lossless.dll para MAKO")
            description: qsTr("Copia tu Lossless.dll legal a la carpeta que busca MAKO (opcional; MAKO FG usa su propio modelo)")
            Button {
                id: makoBtn
                text: app.makoBusy ? qsTr("...") : qsTr("Elegir DLL…")
                enabled: !app.makoBusy
                onClicked: app.pickMakoDll()
            }
        }
    }
}
