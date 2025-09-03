import QtQuick 2.15
import QtQuick.Controls 2.5
import QtLocation 5.15
import QtPositioning 5.15
import QtGraphicalEffects 1.15

Item {
    id: root
    anchors.fill: parent

    QtObject {
        id: loaderUtil
        function loadPathFromFile(filePath) {
            var xhr = new XMLHttpRequest();
            xhr.open("GET", filePath, false);
            try { xhr.send(); } catch(err) {
                console.log("File open error!");
                return [];
            }
            var points = [];
            if (xhr.status === 200 || xhr.status === 0) {
                var lines = xhr.responseText.split('\n');
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim();
                    if (line.length > 0) {
                        var latlon = line.split(",");
                        if(latlon.length === 2) {
                            var lat = parseFloat(latlon[0]);
                            var lon = parseFloat(latlon[1]);
                            if (!isNaN(lat) && !isNaN(lon))
                                points.push(QtPositioning.coordinate(lat, lon));
                        }
                    }
                }
            } else {
                console.log("File not loaded, status: " + xhr.status)
            }
            return points;
        }
    }

    property var carPath: loaderUtil.loadPathFromFile("qrc:/10th-Data - Copy.txt")
    property int carIndex1: 0
    property int carIndex2: carPath.length > 0 ? carPath.length-1 : 0

    property real car1Lat: carPath.length > 0 ? carPath[carIndex1].latitude : 0
    property real car1Lon: carPath.length > 0 ? carPath[carIndex1].longitude : 0
    property real car2Lat: carPath.length > 1 ? carPath[carIndex2].latitude : 0
    property real car2Lon: carPath.length > 1 ? carPath[carIndex2].longitude : 0

    property var car1TargetCoord: QtPositioning.coordinate(30.745130, 31.459581)
    property var car2TargetCoord: QtPositioning.coordinate(30.759726, 31.459800)
    property bool car1Stopped: false
    property bool car2Stopped: false

    property string alertMessage: ""
    property color alertColor: "transparent"
    property bool isMoving: false
    property bool isPaused: false
    property bool didZoomIn: false
    property bool carsClose: false
    property bool car1Passed: false

    property real initialZoom: 16.5
    property real stopZoom: 17.5
    property int alertTimeout: 500000

    property var car1FullPath: []
    property var car2FullPath: []

    function updatePaths() {
        car1FullPath = carPath.slice(0, carIndex1 + 1);
        if (car1Stopped) {
            car1FullPath.push(car1TargetCoord);
        }
        car2FullPath = carPath.slice(carIndex2, carPath.length).reverse();
        if (car2Stopped) {
            car2FullPath.push(car2TargetCoord);
        }
    }

    Timer {
        id: alertTimer
        interval: alertTimeout
        repeat: false
        running: false
        onTriggered: {
            if (alertMessage !== "" && alertMessage.indexOf("stopped") === -1) {
                alertMessage = ""
                alertColor = "transparent"
            }
        }
    }

    function carsCenter() {
        return QtPositioning.coordinate(
            (car1Lat + car2Lat) / 2,
            (car1Lon + car2Lon) / 2
        );
    }

    function showBothCars() {
        mapView.center = carsCenter()
        mapView.zoomLevel = initialZoom
        didZoomIn = false
    }
    function zoomOnCarsClose() {
        mapView.center = carsCenter()
        mapView.zoomLevel = stopZoom
        didZoomIn = true
    }

    Component.onCompleted: {
        showBothCars();
        updatePaths();
    }

    Button {
        id: startStopButton
        text: isMoving ? "Stop Movement" : isPaused ? "Resume Movement" : "Start Movement"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 20
        anchors.leftMargin: 30
        width: 240
        height: 70
        z: 2
        font.pixelSize: 24
        font.family: "Arial"
        font.bold: true
        background: Rectangle {
            radius: 20
            gradient: Gradient {
                GradientStop { position: 0.0; color: startStopButton.down ? (isMoving ? "#AD1457" : "#01579B") : (isMoving ? "#C2185B" : "#0277BD") }
                GradientStop { position: 1.0; color: startStopButton.down ? (isMoving ? "#C2185B" : "#0277BD") : (isMoving ? "#EC407A" : "#42A5F5") }
            }
            border.color: isMoving ? "#EC407A" : "#42A5F5"
            border.width: 2
            scale: startStopButton.down ? 0.92 : 1.0
            Behavior on scale { NumberAnimation { duration: 100 } }
        }
        contentItem: Text {
            text: startStopButton.text
            font: startStopButton.font
            color: "white"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        Glow {
            anchors.fill: startStopButton.background
            radius: startStopButton.down ? 12 : 8
            samples: 17
            color: isMoving ? "#EC407A" : "#42A5F5"
            source: startStopButton.background
            visible: startStopButton.down
            Behavior on radius { NumberAnimation { duration: 100 } }
        }
        DropShadow {
            anchors.fill: startStopButton.background
            horizontalOffset: startStopButton.down ? 1 : 3
            verticalOffset: startStopButton.down ? 1 : 3
            radius: startStopButton.down ? 6 : 12
            samples: 17
            color: "#60000000"
            source: startStopButton.background
            Behavior on horizontalOffset { NumberAnimation { duration: 100 } }
            Behavior on verticalOffset { NumberAnimation { duration: 100 } }
            Behavior on radius { NumberAnimation { duration: 100 } }
        }
        onClicked: {
            if (carPath.length < 2) return;
            if (car1Stopped && car2Stopped) {
                isMoving = true
                isPaused = false
                carIndex1 = 0
                carIndex2 = carPath.length-1
                car1Lat = carPath[carIndex1].latitude
                car1Lon = carPath[carIndex1].longitude
                car2Lat = carPath[carIndex2].latitude
                car2Lon = carPath[carIndex2].longitude
                car1Stopped = false
                car2Stopped = false
                carsClose = false
                car1Passed = false
                alertMessage = ""
                alertColor = "transparent"
                alertTimer.stop()
                showBothCars()
                updatePaths()
                movementTimer.start()
            } else {
                isMoving = !isMoving
                isPaused = !isMoving
                if (isMoving) {
                    movementTimer.start()
                    if (!didZoomIn && carsClose)
                        zoomOnCarsClose()
                } else {
                    movementTimer.stop()
                }
            }
        }
    }

    Column {
        spacing: 12
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: 30
        z: 2
        Button {
            id: zoomInButton
            text: "+"
            width: 60
            height: 60
            font.pixelSize: 34
            font.family: "Arial"
            font.bold: true
            background: Rectangle {
                radius: 30
                gradient: Gradient {
                    GradientStop { position: 0.0; color: zoomInButton.down ? "#B0BEC5" : "#FFFFFF" }
                    GradientStop { position: 1.0; color: zoomInButton.down ? "#78909C" : "#B0BEC5" }
                }
                border.color: "#455A64"
                border.width: 2
                scale: zoomInButton.down ? 0.92 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }
            }
            contentItem: Text {
                text: zoomInButton.text
                font: zoomInButton.font
                color: "#263238"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Glow {
                anchors.fill: zoomInButton.background
                radius: zoomInButton.down ? 12 : 8
                samples: 17
                color: "#B0BEC5"
                source: zoomInButton.background
                visible: zoomInButton.down
                Behavior on radius { NumberAnimation { duration: 100 } }
            }
            DropShadow {
                anchors.fill: zoomInButton.background
                horizontalOffset: zoomInButton.down ? 1 : 3
                verticalOffset: zoomInButton.down ? 1 : 3
                radius: zoomInButton.down ? 6 : 12
                samples: 17
                color: "#60000000"
                source: zoomInButton.background
                Behavior on horizontalOffset { NumberAnimation { duration: 100 } }
                Behavior on verticalOffset { NumberAnimation { duration: 100 } }
                Behavior on radius { NumberAnimation { duration: 100 } }
            }
            onClicked: { if (mapView.zoomLevel < 21) mapView.zoomLevel += 1 }
        }
        Button {
            id: zoomOutButton
            text: "-"
            width: 60
            height: 60
            font.pixelSize: 34
            font.family: "Arial"
            font.bold: true
            background: Rectangle {
                radius: 30
                gradient: Gradient {
                    GradientStop { position: 0.0; color: zoomOutButton.down ? "#B0BEC5" : "#FFFFFF" }
                    GradientStop { position: 1.0; color: zoomOutButton.down ? "#78909C" : "#B0BEC5" }
                }
                border.color: "#455A64"
                border.width: 2
                scale: zoomOutButton.down ? 0.92 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }
            }
            contentItem: Text {
                text: zoomOutButton.text
                font: zoomOutButton.font
                color: "#263238"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Glow {
                anchors.fill: zoomOutButton.background
                radius: zoomOutButton.down ? 12 : 8
                samples: 17
                color: "#B0BEC5"
                source: zoomOutButton.background
                visible: zoomOutButton.down
                Behavior on radius { NumberAnimation { duration: 100 } }
            }
            DropShadow {
                anchors.fill: zoomOutButton.background
                horizontalOffset: zoomOutButton.down ? 1 : 3
                verticalOffset: zoomOutButton.down ? 1 : 3
                radius: zoomOutButton.down ? 6 : 12
                samples: 17
                color: "#60000000"
                source: zoomOutButton.background
                Behavior on horizontalOffset { NumberAnimation { duration: 100 } }
                Behavior on verticalOffset { NumberAnimation { duration: 100 } }
                Behavior on radius { NumberAnimation { duration: 100 } }
            }
            onClicked: { if (mapView.zoomLevel > 2) mapView.zoomLevel -= 1 }
        }
    }

    Rectangle {
        id: mapBorder
        anchors.fill: mapView
        color: "#FFFFFF"
        opacity: 0.1
        border.color: "#B0BEC5"
        border.width: 3
        z: 1
    }

    Map {
        id: mapView
        anchors.fill: parent
        plugin: Plugin {
            name: "osm"
            PluginParameter {
                name: "osm.mapping.providersrepository.address"
                value: "https://cartodb-basemaps-a.global.ssl.fastly.net/light_all/{z}/{x}/{y}.png"
            }
            PluginParameter {
                name: "osm.mapping.cache.directory"
                value: "C:\Users\ABDO BATISHA\AppData\Local\Tesla_Dashboard_UI\cache\mapcache"
            }
        }
        center: carsCenter()
        zoomLevel: initialZoom
        z: 0

        MapPolyline {
            id: car1Path
            line.width: 4
            line.color: "#0277BD"
            path: car1FullPath
            opacity: 0.7
        }
        MapPolyline {
            id: car2Path
            line.width: 4
            line.color: "#C2185B"
            path: car2FullPath
            opacity: 0.7
        }

        MapQuickItem {
            id: car1
            anchorPoint.x: 17
            anchorPoint.y: 17
            coordinate: QtPositioning.coordinate(car1Lat, car1Lon)
            visible: carPath.length > 0
            sourceItem: Item {
                Image {
                    id: car1Image
                    source: "qrc:/icons/location-icon-blue.svg"
                    width: 34
                    height: 34
                    scale: carsClose && !car1Stopped ? 1.1 + Math.sin(Date.now() / 200) * 0.05 : 1.0
                    Behavior on scale { NumberAnimation { duration: 200 } }
                }
                DropShadow {
                    anchors.fill: car1Image
                    horizontalOffset: carsClose ? 3 : 2
                    verticalOffset: carsClose ? 3 : 2
                    radius: carsClose ? 10 : 8
                    samples: 17
                    color: "#60000000"
                    source: car1Image
                    Behavior on radius { NumberAnimation { duration: 200 } }
                }
                Rectangle {
                    id: car1AlertRect
                    anchors.bottom: car1Image.top
                    anchors.bottomMargin: 6
                    anchors.horizontalCenter: car1Image.horizontalCenter
                    width: car1AlertText.implicitWidth + 24
                    height: car1AlertText.implicitHeight + 14
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#0277BD" }
                        GradientStop { position: 1.0; color: "#42A5F5" }
                    }
                    opacity: 0.95
                    radius: 20
                    border.color: "#42A5F5"
                    border.width: 2
                    visible: carsClose
                    SequentialAnimation on x {
                        running: carsClose
                        loops: Animation.Infinite
                        NumberAnimation { from: 0; to: 2; duration: 100 }
                        NumberAnimation { from: 2; to: -2; duration: 200 }
                        NumberAnimation { from: -2; to: 0; duration: 100 }
                    }
                    Text {
                        id: car1AlertText
                        anchors.centerIn: parent
                        text: carsClose ? "Distance: " + Math.round(QtPositioning.coordinate(car1Lat, car1Lon).distanceTo(QtPositioning.coordinate(car2Lat, car2Lon))) + " m" : ""
                        font.pixelSize: 20
                        font.family: "Arial"
                        font.bold: true
                        color: "white"
                    }
                    DropShadow {
                        anchors.fill: car1AlertText
                        horizontalOffset: 1
                        verticalOffset: 1
                        radius: 6
                        samples: 13
                        color: "#80000000"
                        source: car1AlertText
                        visible: carsClose
                    }
                    Canvas {
                        id: car1Pointer
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom
                        width: 18
                        height: 12
                        visible: carsClose
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.fillStyle = Qt.lighter("#0277BD", 1.2);
                            ctx.beginPath();
                            ctx.moveTo(0, 0);
                            ctx.lineTo(width / 2, height);
                            ctx.lineTo(width, 0);
                            ctx.closePath();
                            ctx.fill();
                        }
                    }
                }
                DropShadow {
                    anchors.fill: car1AlertRect
                    horizontalOffset: 3
                    verticalOffset: 3
                    radius: 12
                    samples: 17
                    color: "#60000000"
                    source: car1AlertRect
                    visible: carsClose
                }
            }
        }
        MapQuickItem {
            id: car2
            anchorPoint.x: 20
            anchorPoint.y: 20
            coordinate: QtPositioning.coordinate(car2Lat, car2Lon)
            visible: carPath.length > 1
            sourceItem: Item {
                Image {
                    id: car2Image
                    source: "qrc:/icons/iconred.svg"
                    width: 40
                    height: 40
                    scale: carsClose && !car2Stopped ? 1.1 + Math.sin(Date.now() / 200) * 0.05 : 1.0
                    Behavior on scale { NumberAnimation { duration: 200 } }
                }
                DropShadow {
                    anchors.fill: car2Image
                    horizontalOffset: carsClose ? 3 : 2
                    verticalOffset: carsClose ? 3 : 2
                    radius: carsClose ? 10 : 8
                    samples: 17
                    color: "#60000000"
                    source: car2Image
                    Behavior on radius { NumberAnimation { duration: 200 } }
                }
                Rectangle {
                    id: car2AlertRect
                    anchors.bottom: car2Image.top
                    anchors.bottomMargin: 6
                    anchors.horizontalCenter: car2Image.horizontalCenter
                    width: car2AlertText.implicitWidth + 24
                    height: car2AlertText.implicitHeight + 14
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#C2185B" }
                        GradientStop { position: 1.0; color: "#EC407A" }
                    }
                    opacity: 0.95
                    radius: 20
                    border.color: "#EC407A"
                    border.width: 2
                    visible: carsClose
                    SequentialAnimation on x {
                        running: carsClose
                        loops: Animation.Infinite
                        NumberAnimation { from: 0; to: 2; duration: 100 }
                        NumberAnimation { from: 2; to: -2; duration: 200 }
                        NumberAnimation { from: -2; to: 0; duration: 100 }
                    }
                    Text {
                        id: car2AlertText
                        anchors.centerIn: parent
                        text: carsClose ? "Distance: " + Math.round(QtPositioning.coordinate(car1Lat, car1Lon).distanceTo(QtPositioning.coordinate(car2Lat, car2Lon))) + " m" : ""
                        font.pixelSize: 20
                        font.family: "Arial"
                        font.bold: true
                        color: "white"
                    }
                    DropShadow {
                        anchors.fill: car2AlertText
                        horizontalOffset: 1
                        verticalOffset: 1
                        radius: 6
                        samples: 13
                        color: "#80000000"
                        source: car2AlertText
                        visible: carsClose
                    }
                    Canvas {
                        id: car2Pointer
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom
                        width: 18
                        height: 12
                        visible: carsClose
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.fillStyle = Qt.lighter("#C2185B", 1.2);
                            ctx.beginPath();
                            ctx.moveTo(0, 0);
                            ctx.lineTo(width / 2, height);
                            ctx.lineTo(width, 0);
                            ctx.closePath();
                            ctx.fill();
                        }
                    }
                }
                DropShadow {
                    anchors.fill: car2AlertRect
                    horizontalOffset: 3
                    verticalOffset: 3
                    radius: 12
                    samples: 17
                    color: "#60000000"
                    source: car2AlertRect
                    visible: carsClose
                }
            }
        }
    }

    Rectangle {
        id: stopAlertRect
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 30
        width: 680
        height: alertMessage !== "" ? 70 : 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0277BD" }
            GradientStop { position: 1.0; color: "#42A5F5" }
        }
        radius: 20
        border.color: "#42A5F5"
        border.width: 2
        visible: alertMessage !== ""
        z: 2
        opacity: alertMessage !== "" ? 1.0 : 0.0
        SequentialAnimation on x {
            running: alertMessage !== ""
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: 2; duration: 100 }
            NumberAnimation { from: 2; to: -2; duration: 200 }
            NumberAnimation { from: -2; to: 0; duration: 100 }
        }
        Text {
            id: stopAlertText
            anchors.centerIn: parent
            text: alertMessage
            font.pixelSize: 26
            font.family: "Arial"
            font.bold: true
            color: "white"
            wrapMode: Text.Wrap
        }
        DropShadow {
            anchors.fill: stopAlertText
            horizontalOffset: 1
            verticalOffset: 1
            radius: 6
            samples: 13
            color: "#80000000"
            source: stopAlertText
            visible: alertMessage !== ""
        }
        DropShadow {
            anchors.fill: parent
            horizontalOffset: 3
            verticalOffset: 3
            radius: 12
            samples: 17
            color: "#60000000"
            source: parent
            visible: alertMessage !== ""
        }
        Glow {
            anchors.fill: parent
            radius: 12
            samples: 17
            color: "#42A5F5"
            source: parent
            visible: alertMessage !== ""
        }
    }

    Timer {
        id: movementTimer
        interval: 40
        repeat: true
        running: false
        property real normalStep: 0.000018
        property real slowStep: normalStep / 2
        property real verySlowStep: normalStep / 4
        property real closeDistance: 50
        property real stopThreshold: 1

        onTriggered: {
            if (!isMoving || carPath.length < 2) return

            var dist = QtPositioning.coordinate(car1Lat, car1Lon).distanceTo(QtPositioning.coordinate(car2Lat, car2Lon))
            carsClose = dist <= closeDistance

            var step1 = carsClose && !car1Passed ? slowStep : normalStep
            var step2 = carsClose && !car1Passed ? verySlowStep : normalStep

            if (carsClose && carIndex1 > carIndex2) {
                car1Passed = true
            }

            if (!car1Stopped && carIndex1 < carPath.length-1) {
                var nextLat1 = carPath[carIndex1+1].latitude
                var nextLon1 = carPath[carIndex1+1].longitude
                var dLat1 = nextLat1 - car1Lat
                var dLon1 = nextLon1 - car1Lon
                var dist1 = Math.sqrt(dLat1*dLat1 + dLon1*dLon1)
                if (dist1 < step1) {
                    carIndex1++
                    car1Lat = carPath[carIndex1].latitude
                    car1Lon = carPath[carIndex1].longitude
                } else {
                    car1Lat += dLat1 * (step1/dist1)
                    car1Lon += dLon1 * (step1/dist1)
                }
                if (QtPositioning.coordinate(car1Lat, car1Lon).distanceTo(car1TargetCoord) <= stopThreshold) {
                    car1Stopped = true
                    car1Lat = car1TargetCoord.latitude
                    car1Lon = car1TargetCoord.longitude
                }
            }

            if (!car2Stopped && carIndex2 > 0) {
                var nextLat2 = carPath[carIndex2-1].latitude
                var nextLon2 = carPath[carIndex2-1].longitude
                var dLat2 = nextLat2 - car2Lat
                var dLon2 = nextLon2 - car2Lon
                var dist2 = Math.sqrt(dLat2*dLat2 + dLon2*dLon2)
                if (dist2 < step2) {
                    carIndex2--
                    car2Lat = carPath[carIndex2].latitude
                    car2Lon = carPath[carIndex2].longitude
                } else {
                    car2Lat += dLat2 * (step2/dist2)
                    car2Lon += dLon2 * (step2/dist2)
                }
                if (QtPositioning.coordinate(car2Lat, car2Lon).distanceTo(car2TargetCoord) <= stopThreshold) {                 car2Stopped = true
                    car2Lat = car2TargetCoord.latitude
                    car2Lon = car2TargetCoord.longitude
                }
            }


            updatePaths();
        }
    }
}

