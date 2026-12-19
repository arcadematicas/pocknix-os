import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Pocknix.Ui

// CalvOS Control --Tools: panel QML de red/servicios sobre AppWindow. Mientras migramos el resto,
// el botón "CalvOS Tools clásico" abre el menú kdialog de pocknix-tools.
AppWindow {
    id: app
    title: qsTr("CalvOS Control")

    readonly property string sshCli: "/usr/bin/pocknix-ssh"
    readonly property string shareCli: "/usr/bin/pocknix-share"
    readonly property string syncthingCli: "/usr/bin/pocknix-syncthing"
    readonly property string toolsCli: "/usr/bin/pocknix-tools"
    readonly property string profileFile: "/var/lib/pocknix/power-profile"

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

    property string hostname: ""
    property string model: ""
    property string profile: ""
    property string systemError: ""
    property bool systemLoading: true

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
        if (sshJob.running)
            return
        const next = !app.sshOn
        sshJob.previous = app.sshOn
        sshJob.desired = next
        app.sshOn = next
        app.sshBusy = true
        app.servicesMessage = ""
        sshJob.start([app.sshCli, next ? "on" : "off"], { root: true })
    }

    function toggleShare() {
        if (shareInstallJob.running || shareJob.running)
            return
        if (!app.shareInstalled) {
            installShare()
            return
        }
        const next = !app.shareOn
        shareJob.previous = app.shareOn
        shareJob.desired = next
        app.shareOn = next
        app.shareBusy = true
        app.servicesMessage = ""
        shareJob.start([app.shareCli, next ? "on" : "off"], { root: true })
    }

    function installShare() {
        if (app.shareInstalled || shareInstallJob.running || shareJob.running)
            return
        shareInstallJob.previous = false
        shareJob.previous = false
        shareJob.desired = true
        app.shareOn = true
        app.shareBusy = true
        app.servicesMessage = ""
        shareInstallJob.start([app.shareCli, "install"], { root: true })
    }

    function toggleSyncthing() {
        if (syncthingInstallJob.running || syncthingJob.running)
            return
        if (!app.syncthingInstalled) {
            installSyncthing()
            return
        }
        const next = !app.syncthingOn
        syncthingJob.previous = app.syncthingOn
        syncthingJob.desired = next
        app.syncthingOn = next
        app.syncthingBusy = true
        app.syncthingMessage = ""
        syncthingJob.start([app.syncthingCli, next ? "on" : "off"], { root: true })
    }

    function installSyncthing() {
        if (app.syncthingInstalled || syncthingInstallJob.running || syncthingJob.running)
            return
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

    function openTools() {
        if (!toolsJob.running)
            toolsJob.start([app.toolsCli])
    }

    function finishSystemRead() {
        app.systemLoading = hostJob.running || modelJob.running || profileJob.running
    }

    function refreshSystem() {
        app.systemError = ""
        if (!hostJob.running)
            hostJob.start(["hostname"])
        if (!modelJob.running) {
            modelJob.start(["sh", "-c",
                            "cat /sys/class/dmi/id/product_name 2>/dev/null || cat /proc/device-tree/model 2>/dev/null"])
        }
        if (!profileJob.running)
            profileJob.start(["cat", app.profileFile])
        app.systemLoading = hostJob.running || modelJob.running || profileJob.running
    }

    function pageAt(index) {
        return [servicesPage, systemPage][index]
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
        if (list.length === 0)
            return
        const at = list.indexOf(activeFocusItem)
        let next = at < 0 ? 0 : at + ((key === Qt.Key_Right || key === Qt.Key_Down) ? 1 : -1)
        next = Math.max(0, Math.min(list.length - 1, next))
        list[next].forceActiveFocus()
    }
    function padPressed(key) {
        if (app.dialogOpen) {
            if (key === Qt.Key_Escape)
                app.closeDialog()
            return
        }
        if (key === Qt.Key_Escape) {
            if (app.currentIndex > 0)
                app.currentIndex--
            return
        }
        if (key === Qt.Key_PageUp) {
            app.currentIndex = Math.max(0, app.currentIndex - 1)
            return
        }
        if (key === Qt.Key_PageDown) {
            app.currentIndex = Math.min(1, app.currentIndex + 1)
            return
        }
        if (key === Qt.Key_Return) {
            const item = activeFocusItem
            if (item && item.clicked && item.enabled)
                item.clicked()
            return
        }
        if (key === Qt.Key_Left || key === Qt.Key_Right
            || key === Qt.Key_Up || key === Qt.Key_Down)
            padNav(key)
    }

    Component.onCompleted: {
        refreshServices()
        refreshSystem()
        Qt.callLater(setInitialFocus)
    }
    onCurrentIndexChanged: Qt.callLater(setInitialFocus)

    Connections {
        target: Pad
        function onPressed(key) { app.padPressed(key) }
    }

    Job {
        id: sshStatusJob
        onFinished: code => {
            if (sshJob.running)
                return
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
            if (shareJob.running || shareInstallJob.running)
                return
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
            if (syncthingJob.running || syncthingInstallJob.running)
                return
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

    Job {
        id: toolsJob
        onFinished: code => {
            if (code !== 0)
                app.notice(qsTr("CalvOS Tools"), error)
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
            if (code === 0) {
                app.profile = output.trim()
            } else {
                app.profile = ""
                app.systemError = qsTr("No se pudo leer el perfil de energía.")
            }
            app.finishSystemRead()
        }
    }

    TabPage {
        id: servicesPage
        title: qsTr("Servicios")
        icon: "network-server-symbolic"

        function initialFocus() { sshRow.forceActiveFocus() }
        function navTargets() {
            return [sshRow, shareRow, shareInstallBtn, syncthingRow,
                syncthingInstallBtn, syncthingOpenBtn, toolsBtn]
        }
        onVisibleChanged: {
            if (visible)
                app.refreshServices()
        }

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

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Theme.spacing
            implicitHeight: toolsCardColumn.implicitHeight + Theme.spacing * 2
            radius: Theme.radius
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            ColumnLayout {
                id: toolsCardColumn
                anchors.fill: parent
                anchors.margins: Theme.spacing
                spacing: Theme.smallSpacing
                QQC2.Label {
                    Layout.fillWidth: true
                    text: qsTr("CalvOS Tools clásico")
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: qsTr("El menú kdialog sigue disponible mientras migramos el resto de herramientas.")
                    color: Theme.textMuted
                    font.pointSize: Theme.smallFontSize
                    wrapMode: Text.WordWrap
                }
                Button {
                    id: toolsBtn
                    text: qsTr("Abrir CalvOS Tools clásico")
                    activeFocusOnTab: true
                    onClicked: app.openTools()
                }
            }
        }
    }

    TabPage {
        id: systemPage
        title: qsTr("Sistema")
        icon: "system-run-symbolic"

        function initialFocus() { refreshSystemBtn.forceActiveFocus() }
        function navTargets() { return [refreshSystemBtn] }
        onVisibleChanged: {
            if (visible)
                app.refreshSystem()
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Sistema")
            font.bold: true
            font.pointSize: Theme.titleFontSize
            wrapMode: Text.WordWrap
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: qsTr("Resumen de solo lectura. Los cambios de energía y servicios se hacen en el asistente o en Tools.")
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
            description: qsTr("Valor guardado por Pocknix; solo lectura")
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
                text: app.sshOn || app.shareOn || app.syncthingOn
                    ? qsTr("Activos") : qsTr("Ninguno")
                tone: app.sshOn || app.shareOn || app.syncthingOn ? "positive" : "neutral"
            }
        }
    }
}
