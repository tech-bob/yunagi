//@ pragma IconTheme Yunagi-Papirus-Dark
//@ pragma UseQApplication
import Quickshell
import Quickshell.Services.UPower
import QtQuick

Scope {
    Bar {}
    Launcher {}
    Dock {}
    Starting {}
    WindowMap {}
    CursorLocator {}
    Info {}
    Power {}
    Clipboard {}
    Settings {}
    Media {}
    PolkitPrompt {}

    // The charger plugged in (UPower leaves battery power); here, as Sounds loads only when first used
    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (!UPower.onBattery)
                Sounds.play("plug");
        }
    }
}
