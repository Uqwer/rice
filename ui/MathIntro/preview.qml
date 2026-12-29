import QtQuick
import Quickshell

ShellRoot {
    FloatingWindow {
        implicitWidth: 1600
        implicitHeight: 900
        title: "Math login preview"
        color: "#203040"

        Item {
            id: stage

            readonly property string shots: Quickshell.env("MATH_SHOTS") ?? ""
            property string typed: ""

            function submit() {
                field.busy = true;
                check.restart();
            }

            function shot(name) {
                stage.grabToImage(r => r.saveToFile(stage.shots + "/" + name + ".png"));
            }

            readonly property var forced: (Quickshell.env("MATH_SIZE") ?? "").split("x").map(Number)

            width: forced.length === 2 ? forced[0] : parent.width
            height: forced.length === 2 ? forced[1] : parent.height
            focus: true
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape)
                    Qt.quit();
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    submit();
                else if (event.key === Qt.Key_Backspace)
                    typed = typed.slice(0, -1);
                else
                    typed += event.text;
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#35507a" }
                    GradientStop { position: 1; color: "#c06a5a" }
                }
                Text {
                    anchors.centerIn: parent
                    text: "Desktop (Enter = again, Esc = quit)"
                    color: "white"
                    font.pixelSize: 30
                }
            }

            MathReveal {
                id: reveal
                anchors.fill: parent
                visible: !field.visible
            }

            MathField {
                id: field
                anchors.fill: parent
            }

            Rectangle {
                anchors.centerIn: parent
                width: 300
                height: 54
                radius: 27
                color: "#cc0a1a12"
                border.color: "#4dff9a"
                opacity: field.visible && !field.launching ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 250 } }
                Text {
                    anchors.centerIn: parent
                    color: "#d6ffe4"
                    font.pixelSize: 17
                    text: stage.typed ? "•".repeat(stage.typed.length) : "demo · type x to fail"
                }
            }

            Timer {
                id: check
                interval: 900
                onTriggered: {
                    field.busy = false;
                    if (stage.typed === "x") {
                        field.fail();
                    } else {
                        field.launching = true;
                        black.restart();
                    }
                    stage.typed = "";
                }
            }
            Timer {
                id: black
                interval: 2300
                onTriggered: {
                    field.visible = false;
                    field.launching = false;
                    reveal.start();
                }
            }
            Connections {
                target: reveal
                function onFinished() {
                    again.restart();
                }
            }
            Timer {
                id: again
                interval: 2500
                onTriggered: field.visible = true
            }

            Timer {
                property int step: 0
                interval: 100
                repeat: true
                running: stage.shots !== ""
                onTriggered: {
                    step++;
                    if (step === 40) stage.shot("1-idle");
                    if (step === 42) stage.submit();
                    if (step === 50) stage.shot("2-busy");
                    if (step === 57) stage.shot("3-burst");
                    if (step === 81) stage.shot("4-reveal");
                    if (step === 95) Qt.quit();
                }
            }
        }
    }
}
