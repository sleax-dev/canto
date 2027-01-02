import QtQuick

// Razor-sharp GPU SDF rounded-corner artwork component (fixes Qt Quick's rectangular `clip: true`!)
Item {
    id: rImg
    property url source: ""
    property real radius: 10
    property real radiusTop: radius
    property real radiusBottom: radius
    property bool asynchronous: true
    readonly property int status: img.status
    // Apple serves any size, so ask for what is shown: a full cover costs 1.4 MB of memory.
    // Only ever grows, or a resize would reload the picture.
    property int pixels: 0
    readonly property int wanted: {
        var px = Math.max(width, height) * Screen.devicePixelRatio
        return px <= 0 ? 0 : px <= 120 ? 120 : px <= 300 ? 300 : px <= 450 ? 450 : px <= 640 ? 600 : 1000
    }
    readonly property string address: pixels ? String(source).replace("/600x600bb.", "/" + pixels + "x" + pixels + "bb.") : ""
    onAddressChanged: img.tries = 0
    onWantedChanged: if (wanted > pixels) pixels = wanted
    Component.onCompleted: pixels = wanted

    // A larger picture of the same cover takes the place of the smaller one when it is there, without
    // a gap. Another cover (lists use their rows again) never shows the one before it.
    property url shownFor: ""
    readonly property bool ready: img.status === Image.Ready || (img.status === Image.Loading && String(shownFor) === String(source))

    readonly property bool useShader: GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown

    Image {
        id: img
        anchors.fill: parent
        visible: !rImg.useShader && rImg.ready
        retainWhileLoading: true
        source: rImg.address
        sourceSize: rImg.pixels ? Qt.size(rImg.pixels, rImg.pixels) : undefined
        fillMode: Image.PreserveAspectCrop
        asynchronous: rImg.asynchronous
        smooth: true
        // A connection that broke must not leave a hole in the page
        property int tries: 0
        onStatusChanged: {
            if (status === Image.Ready) rImg.shownFor = rImg.source
            else if (status === Image.Error && tries < 3 && /^https/.test(source)) again.start()
        }
    }
    Timer {
        id: again
        interval: 700 * (img.tries + 1)
        onTriggered: {
            img.tries++
            img.source = ""
            img.source = Qt.binding(function() { return rImg.address })
        }
    }

    // Reads the texture of the picture itself: a copy for every cover doubled the memory of the graphics card
    ShaderEffect {
        anchors.fill: parent
        visible: rImg.useShader && rImg.ready
        supportsAtlasTextures: true
        property Image source: img
        property real u_radiusTop: rImg.radiusTop
        property real u_radiusBottom: rImg.radiusBottom
        property size u_size: Qt.size(Math.max(4, rImg.width), Math.max(4, rImg.height))
        readonly property real shape: img.implicitWidth * height / Math.max(1, img.implicitHeight * width)
        property size u_crop: Qt.size(Math.min(1, 1 / shape), Math.min(1, shape))
        fragmentShader: "qrc:/canto/shaders/rounded_image.frag.qsb"
    }
}
