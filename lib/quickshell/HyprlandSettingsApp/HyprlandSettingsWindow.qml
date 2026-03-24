import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.shared

FloatingWindow {
    id: root
    visible: true // Set to false in production, toggled via IPC
    title: "ML4W Hyprland Settings"
    implicitWidth: 900
    implicitHeight: 600

    Theme { id: theme }
    color: theme.background 

    // Absolute path to the headless bash script
    property string scriptPath: Quickshell.env("HOME") + "/.local/bin/ml4w-hyprland-settings"

    // --- State Management ---
    property var schemaData: ({})
    property var stateData: ({})
    property var userData: ({})
    
    property var categories: []
    property string selectedCategory: "⭐ Changed Variables"

    // --- Data Loaders ---
    Process {
        command: ["cat", Quickshell.env("HOME") + "/.local/share/ml4w-hyprland-settings/hyprland_schema.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.schemaData = JSON.parse(this.text.trim()); } catch(e) {}
                var cats = Object.keys(root.schemaData);
                cats.unshift("⭐ Changed Variables");
                root.categories = cats;
            }
        }
    }

    Process {
        command: ["cat", Quickshell.env("HOME") + "/.cache/ml4w-hyprland-settings/current_state.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.stateData = JSON.parse(this.text.trim()); } catch(e) {}
            }
        }
    }

    Process {
        command: ["cat", Quickshell.env("HOME") + "/.config/ml4w-hyprland-settings/user_settings.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var output = this.text.trim();
                if (output === "") output = "{}";
                try { root.userData = JSON.parse(output); } catch(e) {}
            }
        }
    }

    // Helper to force deep UI updates when objects change
    function triggerDataUpdate() {
        var tempUser = root.userData;
        root.userData = {};
        root.userData = tempUser;
    }

    // --- Main UI Layout ---
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // LEFT: Sidebar Menu
        Rectangle {
            Layout.preferredWidth: 220
            Layout.fillHeight: true
            color: theme.surface 

            ListView {
                anchors.fill: parent
                anchors.margins: 10
                model: root.categories
                spacing: 4
                clip: true

                delegate: ItemDelegate {
                    width: ListView.view.width
                    height: 40
                    
                    background: Rectangle {
                        color: root.selectedCategory === modelData ? theme.primary : "transparent"
                        radius: 6
                    }

                    contentItem: Text {
                        text: modelData
                        color: root.selectedCategory === modelData ? theme.on_primary : theme.on_surface
                        font.pixelSize: 15
                        font.bold: root.selectedCategory === modelData
                        verticalAlignment: Text.AlignVCenter
                    }

                    onClicked: root.selectedCategory = modelData
                }
            }
        }

        // RIGHT: Content Area
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "transparent"

            ScrollView {
                anchors.fill: parent
                anchors.margins: 20
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    width: parent.width - 20
                    spacing: 15

                    // Content Header
                    Text {
                        text: root.selectedCategory
                        font.pixelSize: 24
                        font.bold: true
                        color: theme.primary
                        Layout.bottomMargin: 10
                    }

                    // Dynamic Variable List Generator
                    Repeater {
                        model: {
                            if (root.selectedCategory === "⭐ Changed Variables") {
                                var changedVars = [];
                                for (var cat in root.userData) {
                                    for (var v in root.userData[cat]) {
                                        changedVars.push({ category: cat, name: v });
                                    }
                                }
                                return changedVars;
                            } else {
                                if (!root.schemaData[root.selectedCategory]) return [];
                                var vars = Object.keys(root.schemaData[root.selectedCategory]);
                                return vars.map(function(v) { return { category: root.selectedCategory, name: v }; });
                            }
                        }

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 60
                            color: theme.surface 
                            radius: 10

                            // Helper properties
                            property string varName: modelData.name
                            property string varCat: modelData.category
                            property string varType: root.schemaData[varCat][varName] ? root.schemaData[varCat][varName].type : "str"
                            property var currentValue: root.stateData[varCat] ? root.stateData[varCat][varName] : ""
                            property bool isChanged: root.userData[varCat] !== undefined && root.userData[varCat][varName] !== undefined

                            border.color: isChanged ? theme.primary : "transparent"
                            border.width: isChanged ? 1 : 0

                            Process {
                                id: actionProcess
                                running: false
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 15
                                spacing: 15

                                // Left Side: Variable Name & Type
                                ColumnLayout {
                                    Layout.fillWidth: true // This acts as a spring, pushing everything else to the right
                                    spacing: 4
                                    
                                    Text {
                                        text: root.selectedCategory === "⭐ Changed Variables" ? (varCat + " : " + varName) : varName
                                        color: theme.on_surface
                                        font.pixelSize: 15
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Type: " + varType
                                        color: theme.on_surface_variant
                                        font.pixelSize: 12
                                    }
                                }

                                // Right Side: Controls (Now strictly aligned to the right)
                                RowLayout {
                                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                    spacing: 15

                                    // Revert Button
                                    Button {
                                        visible: isChanged
                                        text: "Revert"
                                        background: Rectangle {
                                            color: "transparent"
                                            border.color: theme.error
                                            radius: 5
                                        }
                                        contentItem: Text {
                                            text: parent.text
                                            color: theme.error
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                        onClicked: {
                                            actionProcess.command = [root.scriptPath, "--remove", varCat, varName];
                                            actionProcess.running = true;
                                            
                                            delete root.userData[varCat][varName];
                                            if (Object.keys(root.userData[varCat]).length === 0) {
                                                delete root.userData[varCat];
                                            }
                                            root.triggerDataUpdate();
                                        }
                                    }

                                    // Switch Control (For booleans)
                                    Switch {
                                        visible: varType === "bool"
                                        checked: currentValue === true || currentValue === "true" || currentValue === 1
                                        
                                        indicator: Rectangle {
                                            implicitWidth: 46
                                            implicitHeight: 24
                                            x: parent.leftPadding
                                            y: parent.height / 2 - height / 2
                                            radius: 12
                                            color: parent.checked ? theme.primary : theme.background
                                            border.color: parent.checked ? theme.primary : theme.on_surface_variant
                                            border.width: 1

                                            Rectangle {
                                                x: parent.checked ? parent.width - width - 2 : 2
                                                y: 2
                                                width: 20
                                                height: 20
                                                radius: 10
                                                color: parent.checked ? theme.on_primary : theme.on_surface_variant
                                                Behavior on x { NumberAnimation { duration: 150 } }
                                            }
                                        }

                                        onClicked: {
                                            var newVal = checked ? "true" : "false";
                                            actionProcess.command = [root.scriptPath, "--set", varCat, varName, newVal];
                                            actionProcess.running = true;
                                            
                                            root.stateData[varCat][varName] = newVal;
                                            if (!root.userData[varCat]) root.userData[varCat] = {};
                                            root.userData[varCat][varName] = newVal;
                                            root.triggerDataUpdate();
                                        }
                                    }

                                    // TextField Control (For everything else)
                                    TextField {
                                        id: inputField
                                        visible: varType !== "bool"
                                        text: currentValue === "[[EMPTY]]" ? "" : currentValue
                                        Layout.preferredWidth: 200 // Slightly wider for better UX
                                        color: theme.on_surface
                                        leftPadding: 10
                                        rightPadding: 10
                                        
                                        background: Rectangle {
                                            color: theme.background
                                            radius: 6
                                            // Always show a subtle border, highlight it strongly when focused
                                            border.color: inputField.activeFocus ? theme.primary : theme.on_surface_variant
                                            border.width: inputField.activeFocus ? 2 : 1
                                        }

                                        onEditingFinished: {
                                            var newVal = text;
                                            if (newVal == currentValue || newVal === "") return;

                                            actionProcess.command = [root.scriptPath, "--set", varCat, varName, newVal];
                                            actionProcess.running = true;
                                            
                                            root.stateData[varCat][varName] = newVal;
                                            if (!root.userData[varCat]) root.userData[varCat] = {};
                                            root.userData[varCat][varName] = newVal;
                                            root.triggerDataUpdate();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}