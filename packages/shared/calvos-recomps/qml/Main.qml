import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Pocknix.Ui

// CalvOS Recomps: visor de recompilaciones ARM64 del catálogo de RecompLauncher.
// Prototipo de solo lectura (lista + detalle + enlaces). No instala ni descarga binarios.
AppWindow {
    id: app
    title: qsTr("CalvOS Recomps")

    readonly property string catalogCli: "/usr/bin/calvos-recomps-catalog"
    property bool loading: false
    property string errorText: ""
    property string updated: ""
    property int total: 0
    property var allApps: []
    property var apps: []
    property string query: ""
    property var selected: null

    property bool deepLoading: false
    property string deepStatus: ""
    property double deepProgress: 0
    property string deepError: ""

    property bool repoLoading: false
    property string repoError: ""
    property string repoStatus: ""
    property var repoAssets: []

    function normalizeText(value) {
        return String(value || "").toLowerCase()
    }

    function matchesQuery(item, q) {
        if (!q)
            return true
        const needle = normalizeText(q)
        const hay = [
            item.name, item.game, item.repo, item.id,
            (item.tags || []).join(" "),
            (item.features || []).join(" ")
        ].join(" ").toLowerCase()
        return hay.indexOf(needle) !== -1
    }

    function applyFilter() {
        const q = String(app.query || "").trim()
        const out = []
        for (let i = 0; i < app.allApps.length; ++i) {
            if (matchesQuery(app.allApps[i], q))
                out.push(app.allApps[i])
        }
        app.apps = out
    }

    function loadCatalog(refresh) {
        if (catalogJob.running)
            return
        app.loading = true
        app.errorText = ""
        const cmd = [app.catalogCli, "--json"]
        if (refresh)
            cmd.push("--refresh")
        catalogJob.refreshing = !!refresh
        catalogJob.start(cmd)
    }

    function runDeepScan() {
        if (deepJob.running)
            return
        app.deepLoading = true
        app.deepError = ""
        app.deepStatus = qsTr("Buscando builds ARM64 en GitHub...")
        app.deepProgress = 0
        deepJob.start([app.catalogCli, "--deep", "--json"])
    }

    function scanSelectedRepo() {
        if (!app.selected || !app.selected.repo || repoJob.running)
            return
        app.repoLoading = true
        app.repoError = ""
        app.repoStatus = qsTr("Consultando releases en GitHub...")
        app.repoAssets = []
        repoJob.targetRepo = String(app.selected.repo || "")
        repoJob.start([app.catalogCli, "--repo", String(app.selected.repo), "--json"])
    }

    function openDetail(item) {
        if (detailSheet.opened)
            return
        app.selected = item
        app.repoLoading = false
        app.repoError = ""
        app.repoStatus = ""
        app.repoAssets = Array.isArray(item.github_assets) ? item.github_assets : []
        detailSheet.open()
        Qt.callLater(function() {
            if (detailCloseBtn.visible)
                detailCloseBtn.forceActiveFocus()
        })
    }

    function closeDetail() {
        if (detailSheet.opened)
            detailSheet.close()
    }

    function openUrl(url) {
        if (!url || openJob.running)
            return
        openJob.targetUrl = url
        openJob.start(["xdg-open", url])
    }

    function displaySize(bytes) {
        const n = Number(bytes)
        if (!isFinite(n) || n <= 0)
            return ""
        const units = ["B", "KB", "MB", "GB"]
        let v = n
        let u = 0
        while (v >= 1024 && u < units.length - 1) {
            v /= 1024
            u++
        }
        const fixed = v >= 10 || u === 0 ? 0 : 1
        return v.toFixed(fixed) + " " + units[u]
    }

    function displayDownloads(value) {
        const n = Number(value)
        if (!isFinite(n) || n < 0)
            return ""
        return String(Math.round(n))
    }

    function detailField(label, value) {
        const v = String(value || "").trim()
        return v ? label + ": " + v : ""
    }

    function cardTargets() {
        const list = []
        for (let i = 0; i < cardsRepeater.count; ++i) {
            const item = cardsRepeater.itemAt(i)
            if (item && item.visible && item.enabled && item.navFocus)
                list.push(item)
        }
        return list
    }

    function currentPage() {
        return mainPage
    }

    function navTargets() {
        const base = [searchField, refreshBtn, deepScanBtn, deepRetryBtn, retryBtn]
        return base.concat(cardTargets())
    }

    function setInitialFocus() {
        if (detailSheet.opened) {
            detailCloseBtn.forceActiveFocus()
            return
        }
        if (refreshBtn.visible)
            refreshBtn.forceActiveFocus()
    }

    function moveFocus(key) {
        const list = navTargets().filter(function(item) { return item.visible && item.enabled })
        if (list.length === 0)
            return
        const at = list.indexOf(activeFocusItem)
        let next = at < 0 ? 0 : at + ((key === Qt.Key_Right || key === Qt.Key_Down) ? 1 : -1)
        next = Math.max(0, Math.min(list.length - 1, next))
        list[next].forceActiveFocus()
        // Mantener la tarjeta visible dentro del Flickable de la TabPage.
        const item = list[next]
        if (item && item.mapToItem) {
            const pos = item.mapToItem(mainPage.contentItem || mainPage, 0, 0)
            const y = pos.y
            const bottom = y + item.height
            const viewTop = mainPage.contentY
            const viewBottom = viewTop + mainPage.height
            if (y < viewTop)
                mainPage.contentY = Math.max(0, y - Theme.spacing)
            else if (bottom > viewBottom)
                mainPage.contentY = Math.max(0, bottom - mainPage.height + Theme.spacing)
        }
    }

    function sheetNavTargets() {
        const list = [detailScanRepoBtn, detailLauncherBtn, detailGithubBtn, detailCloseBtn]
        for (let i = 0; i < repoAssetsRepeater.count; ++i) {
            const item = repoAssetsRepeater.itemAt(i)
            if (item && item.navButton && item.navButton.visible && item.navButton.enabled)
                list.push(item.navButton)
        }
        return list.filter(function(item) {
            return item.visible && item.enabled
        })
    }

    function moveSheetFocus(key) {
        const list = sheetNavTargets()
        if (list.length === 0)
            return
        const at = list.indexOf(activeFocusItem)
        let next = at < 0 ? 0 : at + ((key === Qt.Key_Right || key === Qt.Key_Down) ? 1 : -1)
        next = Math.max(0, Math.min(list.length - 1, next))
        list[next].forceActiveFocus()
    }

    function padPressed(key) {
        if (app.dialogOpen)
            return
        if (detailSheet.opened) {
            if (key === Qt.Key_Escape || key === Qt.Key_Back) {
                closeDetail()
                return
            }
            if (key === Qt.Key_Return) {
                const item = activeFocusItem
                if (item && item.clicked && item.enabled)
                    item.clicked()
                return
            }
            if (key === Qt.Key_Left || key === Qt.Key_Right
                || key === Qt.Key_Up || key === Qt.Key_Down) {
                moveSheetFocus(key)
            }
            return
        }
        if (key === Qt.Key_Escape || key === Qt.Key_Back) {
            Qt.quit()
            return
        }
        if (key === Qt.Key_Return) {
            const item = activeFocusItem
            if (item === searchField)
                return
            if (item && item.clicked && item.enabled)
                item.clicked()
            return
        }
        if (key === Qt.Key_Left || key === Qt.Key_Right
            || key === Qt.Key_Up || key === Qt.Key_Down) {
            // Si el campo de búsqueda tiene foco, dejar que las flechas muevan el cursor
            // solo no aplica aquí porque padNav usa teclas Qt; permitir salir con arriba/abajo.
            if (activeFocusItem === searchField && (key === Qt.Key_Left || key === Qt.Key_Right))
                return
            moveFocus(key)
        }
    }

    Component.onCompleted: {
        loadCatalog(false)
        Qt.callLater(setInitialFocus)
    }

    Connections {
        target: Pad
        function onPressed(key) { app.padPressed(key) }
    }

    Job {
        id: catalogJob
        property bool refreshing: false
        onFinished: code => {
            app.loading = false
            if (code !== 0) {
                app.errorText = error || qsTr("No se pudo cargar el catálogo.")
                if (app.allApps.length === 0)
                    app.toast(qsTr("Catálogo no disponible"), app.errorText)
                return
            }
            try {
                const data = JSON.parse(String(output || "{}"))
                if (data && data.error && (!data.apps || data.apps.length === 0)) {
                    app.errorText = String(data.error)
                    return
                }
                app.allApps = Array.isArray(data.apps) ? data.apps : []
                app.total = Number(data.total || app.allApps.length || 0)
                app.updated = String(data.updated || "")
                app.errorText = ""
                app.applyFilter()
                if (refreshing)
                    app.toast(qsTr("Catálogo actualizado"), qsTr("%1 juegos ARM64").arg(app.total))
            } catch (e) {
                app.errorText = qsTr("Respuesta inválida del catálogo.")
            }
        }
    }

    Job {
        id: openJob
        property string targetUrl: ""
        onFinished: code => {
            if (code !== 0)
                app.notice(qsTr("No se pudo abrir el enlace"), error || targetUrl)
        }
    }

    Job {
        id: deepJob
        onEvent: payload => {
            const ev = (typeof payload === "string") ? JSON.parse(payload) : (payload || {})
            if (ev.text)
                app.deepStatus = String(ev.text)
            if (ev.progress !== undefined)
                app.deepProgress = Number(ev.progress || 0)
        }
        onFinished: code => {
            app.deepLoading = false
            if (code !== 0) {
                app.deepError = error || qsTr("No se pudo completar la búsqueda en GitHub.")
                app.deepStatus = ""
                return
            }
            try {
                const data = JSON.parse(String(output || "{}"))
                if (data && data.error && (!data.apps || data.apps.length === 0)) {
                    app.deepError = String(data.error)
                    app.deepStatus = ""
                    return
                }
                app.allApps = Array.isArray(data.apps) ? data.apps : app.allApps
                app.total = Number(data.total || app.allApps.length || 0)
                app.updated = String(data.updated || app.updated)
                app.deepError = ""
                app.deepStatus = qsTr("Búsqueda completada: %1 juegos ARM64 (%2 nuevos por GitHub)")
                    .arg(app.total)
                    .arg(Number(data.deep_total || 0))
                app.applyFilter()
            } catch (e) {
                app.deepError = qsTr("Respuesta inválida de la búsqueda en GitHub.")
                app.deepStatus = ""
            }
        }
    }

    Job {
        id: repoJob
        property string targetRepo: ""
        onFinished: code => {
            app.repoLoading = false
            if (code !== 0) {
                app.repoError = error || qsTr("No se pudo consultar el repositorio.")
                app.repoStatus = ""
                return
            }
            try {
                const data = JSON.parse(String(output || "{}"))
                if (data && data.error) {
                    app.repoError = String(data.error)
                    app.repoStatus = ""
                    app.repoAssets = []
                    return
                }
                const assets = Array.isArray(data.arm64_assets) ? data.arm64_assets : []
                app.repoAssets = assets
                app.repoError = ""
                app.repoStatus = assets.length > 0
                    ? qsTr("Se encontraron %1 assets ARM64.").arg(assets.length)
                    : qsTr("No se encontraron assets ARM64 en las releases de este repositorio.")
                // Actualizar el item seleccionado en memoria para mostrar badge/abrir luego.
                if (app.selected) {
                    const updated = Object.assign({}, app.selected)
                    updated.github_assets = assets
                    if (assets.length > 0) {
                        updated.github_tag = String(assets[0].tag || updated.github_tag || "")
                        updated.github_asset = String(assets[0].name || updated.github_asset || "")
                        updated.github_url = String(assets[0].url || updated.github_url || "")
                    }
                    app.selected = updated
                }
            } catch (e) {
                app.repoError = qsTr("Respuesta inválida del proxy de GitHub.")
                app.repoStatus = ""
            }
        }
    }

    TabPage {
        id: mainPage
        title: qsTr("Recomps")
        icon: "applications-games"

        function initialFocus() { refreshBtn.forceActiveFocus() }
        function navTargets() { return app.navTargets() }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                QQC2.Label {
                    Layout.fillWidth: true
                    text: qsTr("Recomps ARM")
                    font.bold: true
                    font.pointSize: Theme.titleFontSize
                    wrapMode: Text.WordWrap
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: qsTr("Recompilaciones nativas para Linux ARM64, listas para explorar en CalvOS.")
                    color: Theme.textMuted
                    wrapMode: Text.WordWrap
                }
            }

            StatusBadge {
                text: app.loading ? qsTr("Cargando...")
                    : qsTr("%1 juegos ARM64").arg(app.total)
                tone: app.loading ? "accent" : (app.total > 0 ? "positive" : "neutral")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.smallSpacing

            QQC2.TextField {
                id: searchField
                Layout.fillWidth: true
                placeholderText: qsTr("Buscar por nombre, juego, repo o etiqueta")
                text: app.query
                activeFocusOnTab: true
                onTextChanged: {
                    if (app.query !== text) {
                        app.query = text
                        app.applyFilter()
                    }
                }
                Keys.onDownPressed: app.moveFocus(Qt.Key_Down)
                Keys.onUpPressed: app.moveFocus(Qt.Key_Up)
            }

            Button {
                id: refreshBtn
                text: qsTr("Actualizar")
                kind: Button.Primary
                enabled: !app.loading && !app.deepLoading
                activeFocusOnTab: true
                onClicked: app.loadCatalog(true)
            }

            Button {
                id: deepScanBtn
                text: app.deepLoading ? qsTr("Buscando...") : qsTr("Buscar más ARM64 en GitHub")
                enabled: !app.loading && !app.deepLoading
                activeFocusOnTab: true
                onClicked: app.runDeepScan()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.smallSpacing / 2
            visible: app.deepLoading || app.deepStatus !== "" || app.deepError !== ""

            QQC2.Label {
                Layout.fillWidth: true
                visible: app.deepStatus !== "" || app.deepLoading
                text: app.deepStatus !== "" ? app.deepStatus : qsTr("Buscando builds ARM64 en GitHub...")
                color: Theme.textMuted
                font.pointSize: Theme.smallFontSize
                wrapMode: Text.WordWrap
            }

            QQC2.ProgressBar {
                Layout.fillWidth: true
                visible: app.deepLoading
                from: 0
                to: 1
                value: app.deepProgress
            }

            RowLayout {
                Layout.fillWidth: true
                visible: app.deepError !== ""
                spacing: Theme.smallSpacing
                QQC2.Label {
                    Layout.fillWidth: true
                    text: app.deepError
                    color: Theme.negative
                    font.pointSize: Theme.smallFontSize
                    wrapMode: Text.WordWrap
                }
                Button {
                    id: deepRetryBtn
                    text: qsTr("Reintentar")
                    activeFocusOnTab: true
                    enabled: !app.deepLoading
                    onClicked: app.runDeepScan()
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: app.updated !== ""
            text: app.updated !== "" ? qsTr("Catálogo: %1").arg(app.updated) : ""
            color: Theme.textMuted
            font.pointSize: Theme.smallFontSize
            wrapMode: Text.WordWrap
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: app.query.trim() !== "" && !app.loading
            text: qsTr("Mostrando %1 de %2").arg(app.apps.length).arg(app.total)
            color: Theme.textMuted
            font.pointSize: Theme.smallFontSize
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            visible: app.loading && app.allApps.length === 0
            spacing: Theme.spacing
            QQC2.BusyIndicator {
                implicitWidth: Theme.iconSize * 0.6
                implicitHeight: implicitWidth
                running: app.loading && app.allApps.length === 0
            }
            QQC2.Label {
                text: qsTr("Cargando catálogo...")
                color: Theme.textMuted
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: app.errorText !== "" && app.allApps.length === 0 && !app.loading
            text: app.errorText
            color: Theme.negative
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            visible: app.errorText !== "" && app.allApps.length === 0 && !app.loading
            spacing: Theme.smallSpacing
            Button {
                id: retryBtn
                text: qsTr("Reintentar")
                kind: Button.Primary
                activeFocusOnTab: true
                onClicked: app.loadCatalog(false)
            }
            QQC2.Label {
                Layout.fillWidth: true
                text: qsTr("Si ya había caché, se usará automáticamente sin red.")
                color: Theme.textMuted
                font.pointSize: Theme.smallFontSize
                wrapMode: Text.WordWrap
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: !app.loading && app.errorText === "" && app.apps.length === 0 && app.total > 0
            text: qsTr("No hay resultados para “%1”.").arg(app.query)
            color: Theme.textMuted
            wrapMode: Text.WordWrap
        }

        Repeater {
            id: cardsRepeater
            model: app.apps

            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool navFocus: true
                property bool pressed: false
                signal clicked()

                Layout.fillWidth: true
                implicitHeight: Math.max(Theme.touchTarget * 2, cardContent.implicitHeight + Theme.spacing * 2)
                radius: Theme.radius
                color: activeFocus ? Theme.surfaceHigh : Theme.surface
                border.width: activeFocus ? 2 : 1
                border.color: activeFocus ? Theme.accent : Theme.border
                activeFocusOnTab: true

                function activate() {
                    app.openDetail(modelData)
                }

                onClicked: activate()
                Keys.onReturnPressed: activate()
                Keys.onSpacePressed: activate()

                Accessible.name: String(modelData.name || modelData.game || "")
                Accessible.role: Accessible.Button

                TapHandler {
                    onTapped: {
                        card.forceActiveFocus()
                        card.activate()
                    }
                }

                RowLayout {
                    id: cardContent
                    anchors.fill: parent
                    anchors.margins: Theme.spacing
                    spacing: Theme.spacing

                    Rectangle {
                        Layout.preferredWidth: Theme.unit * 4
                        Layout.preferredHeight: Theme.unit * 4
                        Layout.alignment: Qt.AlignTop
                        radius: Theme.smallSpacing
                        color: Theme.surfaceHigh
                        border.width: 1
                        border.color: Theme.border
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 2
                            source: String(card.modelData.icon || "")
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        QQC2.Label {
                            anchors.centerIn: parent
                            visible: !card.modelData.icon
                            text: "🎮"
                            font.pointSize: Theme.titleFontSize
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.smallSpacing / 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.smallSpacing
                            QQC2.Label {
                                Layout.fillWidth: true
                                text: String(card.modelData.name || card.modelData.game || card.modelData.id || "")
                                font.bold: true
                                wrapMode: Text.WordWrap
                            }
                            StatusBadge {
                                visible: String(card.modelData.version || "") !== ""
                                text: String(card.modelData.version || "")
                                tone: "accent"
                            }
                        }

                        QQC2.Label {
                            Layout.fillWidth: true
                            visible: String(card.modelData.game || "") !== "" && String(card.modelData.game || "") !== String(card.modelData.name || "")
                            text: String(card.modelData.game || "")
                            color: Theme.textMuted
                            font.pointSize: Theme.smallFontSize
                            wrapMode: Text.WordWrap
                        }

                        QQC2.Label {
                            Layout.fillWidth: true
                            visible: String(card.modelData.blurb || card.modelData.description || "") !== ""
                            text: String(card.modelData.blurb || card.modelData.description || "")
                            color: Theme.textMuted
                            font.pointSize: Theme.smallFontSize
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: Theme.smallSpacing
                            visible: repoBadge.visible || sizeBadge.visible || downloadsBadge.visible || githubBadge.visible

                            StatusBadge {
                                id: githubBadge
                                visible: String(card.modelData.source || "") === "github"
                                text: qsTr("GitHub")
                                tone: "positive"
                            }
                            StatusBadge {
                                id: repoBadge
                                visible: String(card.modelData.repo || "") !== ""
                                text: String(card.modelData.repo || "")
                                tone: "neutral"
                            }
                            StatusBadge {
                                id: sizeBadge
                                visible: app.displaySize(card.modelData.size) !== ""
                                text: app.displaySize(card.modelData.size)
                                tone: "neutral"
                            }
                            StatusBadge {
                                id: downloadsBadge
                                visible: app.displayDownloads(card.modelData.downloads) !== ""
                                text: qsTr("%1 descargas").arg(app.displayDownloads(card.modelData.downloads))
                                tone: "neutral"
                            }
                        }
                    }

                    QQC2.Label {
                        Layout.alignment: Qt.AlignVCenter
                        text: "›"
                        color: Theme.textMuted
                        font.pointSize: Theme.titleFontSize
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: Theme.spacing
        }
    }

    Sheet {
        id: detailSheet
        maxWidth: Theme.unit * 36
        onOpened: Qt.callLater(function() { if (detailCloseBtn.visible) detailCloseBtn.forceActiveFocus() })
        onClosed: {
            app.selected = null
            Qt.callLater(app.setInitialFocus)
        }

        ColumnLayout {
            width: parent.width
            spacing: Theme.spacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacing

                Rectangle {
                    Layout.preferredWidth: Theme.unit * 4.5
                    Layout.preferredHeight: Theme.unit * 4.5
                    Layout.alignment: Qt.AlignTop
                    radius: Theme.smallSpacing
                    color: Theme.surfaceHigh
                    border.width: 1
                    border.color: Theme.border
                    clip: true
                    visible: !!(app.selected && (app.selected.icon || app.selected.cover))

                    Image {
                        anchors.fill: parent
                        anchors.margins: 2
                        source: app.selected ? String(app.selected.icon || app.selected.cover || "") : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: app.selected ? String(app.selected.name || app.selected.game || "") : ""
                        font.bold: true
                        font.pointSize: Theme.titleFontSize
                        wrapMode: Text.WordWrap
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && String(app.selected.game || "") !== "" && String(app.selected.game || "") !== String(app.selected.name || "")
                        text: app.selected ? String(app.selected.game || "") : ""
                        color: Theme.textMuted
                        wrapMode: Text.WordWrap
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && String(app.selected.repo || "") !== ""
                        text: app.selected ? qsTr("Repositorio: %1").arg(String(app.selected.repo || "")) : ""
                        color: Theme.textMuted
                        font.pointSize: Theme.smallFontSize
                        wrapMode: Text.WordWrap
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, Theme.unit * 14)
                contentWidth: width
                contentHeight: detailBody.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

                ColumnLayout {
                    id: detailBody
                    width: parent.width
                    spacing: Theme.smallSpacing

                    Flow {
                        Layout.fillWidth: true
                        spacing: Theme.smallSpacing
                        visible: app.selected !== null

                        StatusBadge {
                            visible: app.selected && String(app.selected.source || "") === "github"
                            text: qsTr("GitHub")
                            tone: "positive"
                        }
                        StatusBadge {
                            visible: app.selected && String(app.selected.version || "") !== ""
                            text: app.selected ? String(app.selected.version || "") : ""
                            tone: "accent"
                        }
                        StatusBadge {
                            visible: app.selected && app.displaySize(app.selected.size) !== ""
                            text: app.selected ? app.displaySize(app.selected.size) : ""
                            tone: "neutral"
                        }
                        StatusBadge {
                            visible: app.selected && app.displayDownloads(app.selected.downloads) !== ""
                            text: app.selected ? qsTr("%1 descargas").arg(app.displayDownloads(app.selected.downloads)) : ""
                            tone: "neutral"
                        }
                        StatusBadge {
                            visible: app.selected && String(app.selected.handheld || "") !== ""
                            text: app.selected ? qsTr("Handheld: %1").arg(String(app.selected.handheld || "")) : ""
                            tone: "positive"
                        }
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && String(app.selected.blurb || "") !== ""
                        text: app.selected ? String(app.selected.blurb || "") : ""
                        wrapMode: Text.WordWrap
                        font.bold: true
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && String(app.selected.description || "") !== "" && String(app.selected.description || "") !== String(app.selected.blurb || "")
                        text: app.selected ? String(app.selected.description || "") : ""
                        color: Theme.textMuted
                        wrapMode: Text.WordWrap
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && (app.selected.needs || []).length > 0
                        text: app.selected ? qsTr("Requisitos: %1").arg((app.selected.needs || []).join(", ")) : ""
                        wrapMode: Text.WordWrap
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && (app.selected.features || []).length > 0
                        text: app.selected ? qsTr("Funciones: %1").arg((app.selected.features || []).join(", ")) : ""
                        color: Theme.textMuted
                        wrapMode: Text.WordWrap
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && (app.selected.tags || []).length > 0
                        text: app.selected ? qsTr("Etiquetas: %1").arg((app.selected.tags || []).join(", ")) : ""
                        color: Theme.textMuted
                        font.pointSize: Theme.smallFontSize
                        wrapMode: Text.WordWrap
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        visible: app.selected && String(app.selected.asset || "") !== ""
                        text: app.selected ? qsTr("Asset ARM64: %1").arg(String(app.selected.asset || "")) : ""
                        color: Theme.textMuted
                        font.pointSize: Theme.smallFontSize
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: true
                        implicitHeight: ghBox.implicitHeight + Theme.spacing * 2
                        radius: Theme.radius
                        color: Theme.surfaceHigh
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: ghBox
                            anchors.fill: parent
                            anchors.margins: Theme.spacing
                            spacing: Theme.smallSpacing

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.smallSpacing
                                QQC2.Label {
                                    Layout.fillWidth: true
                                    text: qsTr("Assets ARM64 en GitHub")
                                    font.bold: true
                                    wrapMode: Text.WordWrap
                                }
                                Button {
                                    id: detailScanRepoBtn
                                    text: app.repoLoading ? qsTr("Buscando...") : qsTr("Buscar ARM64 en GitHub")
                                    activeFocusOnTab: true
                                    enabled: app.selected && String(app.selected.repo || "") !== "" && !app.repoLoading
                                    onClicked: app.scanSelectedRepo()
                                }
                            }

                            QQC2.Label {
                                Layout.fillWidth: true
                                visible: app.repoStatus !== ""
                                text: app.repoStatus
                                color: Theme.textMuted
                                font.pointSize: Theme.smallFontSize
                                wrapMode: Text.WordWrap
                            }

                            QQC2.Label {
                                Layout.fillWidth: true
                                visible: app.repoError !== ""
                                text: app.repoError
                                color: Theme.negative
                                font.pointSize: Theme.smallFontSize
                                wrapMode: Text.WordWrap
                            }

                            QQC2.BusyIndicator {
                                visible: app.repoLoading
                                running: app.repoLoading
                                Layout.preferredWidth: Theme.iconSize
                                Layout.preferredHeight: Theme.iconSize
                            }

                            QQC2.Label {
                                Layout.fillWidth: true
                                visible: !app.repoLoading && app.repoError === "" && app.repoAssets.length === 0 && app.repoStatus === ""
                                text: qsTr("Pulsa “Buscar ARM64 en GitHub” para consultar las releases del repositorio.")
                                color: Theme.textMuted
                                font.pointSize: Theme.smallFontSize
                                wrapMode: Text.WordWrap
                            }

                            Repeater {
                                id: repoAssetsRepeater
                                model: app.repoAssets
                                delegate: RowLayout {
                                    id: assetRow
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    spacing: Theme.smallSpacing
                                    property alias navButton: openAssetBtn

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        QQC2.Label {
                                            Layout.fillWidth: true
                                            text: String(assetRow.modelData.name || "")
                                            wrapMode: Text.WrapAnywhere
                                            font.pointSize: Theme.smallFontSize
                                        }
                                        QQC2.Label {
                                            Layout.fillWidth: true
                                            text: String(assetRow.modelData.tag || "")
                                            color: Theme.textMuted
                                            font.pointSize: Theme.smallFontSize
                                        }
                                    }
                                    Button {
                                        id: openAssetBtn
                                        text: qsTr("Abrir")
                                        activeFocusOnTab: true
                                        enabled: String(assetRow.modelData.url || "") !== ""
                                        onClicked: app.openUrl(String(assetRow.modelData.url || ""))
                                    }
                                }
                            }
                        }
                    }
                }
            }

            QQC2.Label {
                Layout.fillWidth: true
                text: qsTr("Este visor no descarga ni instala nada todavía.")
                color: Theme.textMuted
                font.pointSize: Theme.smallFontSize
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.smallSpacing

                Button {
                    id: detailLauncherBtn
                    text: qsTr("Abrir en RecompLauncher")
                    kind: Button.Primary
                    activeFocusOnTab: true
                    enabled: app.selected && String(app.selected.page_url || "") !== ""
                    onClicked: if (app.selected) app.openUrl(app.selected.page_url)
                }

                Button {
                    id: detailGithubBtn
                    text: qsTr("Abrir GitHub")
                    activeFocusOnTab: true
                    enabled: app.selected && String(app.selected.repo_url || "") !== ""
                    onClicked: if (app.selected) app.openUrl(app.selected.repo_url)
                }

                Item { Layout.fillWidth: true }

                Button {
                    id: detailCloseBtn
                    text: qsTr("Cerrar")
                    activeFocusOnTab: true
                    onClicked: app.closeDetail()
                }
            }
        }
    }
}
