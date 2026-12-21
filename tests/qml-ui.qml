import QtQuick
import Quickshell
import "Plugin" as Plugin
ShellRoot {
  id: testRoot
  Plugin.PluginTranslations { id: strings }
  property var languageControl: null
  Timer {
    property int phase: 0
    property int attempts: 0
    interval: 100; running: true; repeat: true
    onTriggered: {
      function check(value, message) { if (!value) throw new Error(message) }
      try {
        if (++attempts > 60) throw new Error("QML flow timed out")
        if (phase === 0) {
          if (strings.nativeAvailable) {
            // Omarchy 4.6 reads the language from a file (OMARCHY_LANGUAGE_FILE in tests)
            // instead of offering I18n.setLanguage().
            languageControl = Qt.createQmlObject('import QtQuick; import Quickshell; import Quickshell.Io; import qs.Commons as C; QtObject { property FileView file: FileView { path: Quickshell.env("OMARCHY_LANGUAGE_FILE"); atomicWrites: true; printErrors: false } function setLanguage(code) { if (typeof C.I18n.setLanguage === "function") C.I18n.setLanguage(code); else file.setText(code + "\\n") } }', testRoot)
            languageControl.setLanguage(Quickshell.env("PLUGIN_TEST_LANGUAGE") || "de")
          }
          phase++; return
        }
        if (phase === 1) {
          if (Quickshell.env("PLUGIN_TEST_PREVIEW")) {
            if (strings.language !== (Quickshell.env("PLUGIN_TEST_LANGUAGE") || "de")) return
            var c = panel.children.find(function(child) { return child.snapshot !== undefined })
            c.snapshot = {fingers:["right-index-finger"], auth:{sudo:"configured",polkit:"configured",lock:"not-configured"}, present:true, name:"Simulated fingerprint reader", model:"ThinkPad X1", user:"demo", scanType:"press", packages:[]}
            panel.opened = true
            phase = 10; return
          }
          if (strings.t("Choose a finger") !== "Finger auswählen") return
          check(panel.selectedName === "Rechter Zeigefinger", "translated finger name")
          check(panel.authLabel("sudo") === "Nicht konfiguriert", "auth state display")
          var controller = panel.children.find(function(child) { return child.snapshot !== undefined })
          check(controller !== undefined, "production controller present")
          controller.receive(JSON.stringify({type:"phase", code:"scanning", message:"Scan your right index finger on the sensor.", stages:3}), "operation")
          check(controller.messageCode === "scanning" && controller.stages === 3, "scan phase routing")
          controller.receive(JSON.stringify({type:"scan", code:"enroll-stage-passed", message:"Scan recorded. Lift and reposition your finger.", passed:1, stages:3}), "operation")
          check(controller.messageCode === "enroll-stage-passed" && controller.passed === 1, "scan progress routing")
          check(strings.t(controller.message) !== controller.message, "scan feedback translated at display time")
          controller.receive(JSON.stringify({type:"result", code:"deleted", message:"Fingerprint removed", done:true, success:true}), "operation")
          check(controller.result === "success" && controller.terminalEvent, "terminal routing unchanged")
          panel.chooseHand("left")
          check(panel.selectedFinger === "left-index-finger", "machine finger identifier preserved")
          check(panel.selectedName === "Linker Zeigefinger", "hand selection translated")
          if (!strings.nativeAvailable) {
            check(strings.language === "de-AT", "legacy system locale")
            console.log("PASS: legacy locale fallback, German UI and plugin regression checks")
            Qt.quit(); return
          }
          languageControl.setLanguage("ar"); phase++; return
        }
        if (phase === 10) {
          function findCard(obj) {
            if (obj.objectName === "x1StudioCard") return obj
            var children = obj.children || []
            for (var i=0; i<children.length; ++i) { var found=findCard(children[i]); if (found) return found }
            return null
          }
          var win = panel.data.find(function(child) { return child.contentItem !== undefined })
          var card = win ? findCard(win.contentItem) : null
          check(card !== null, "preview card")
          card.grabToImage(function(result) {
            result.saveToFile(Quickshell.env("PLUGIN_TEST_PREVIEW"))
            console.log("PASS: translated production panel preview")
            Qt.quit()
          })
          running=false; return
        }
        if (phase === 2) {
          if (!strings.rightToLeft) return
          check(strings.t("Choose a finger") !== "Choose a finger", "Arabic catalog")
          languageControl.setLanguage("is"); phase++; return
        }
        if (phase === 3) {
          if (strings.language !== "is" || strings.rightToLeft) return
          check(strings.t("Choose a finger") === "Choose a finger", "English fallback")
          console.log("PASS: native German/Arabic live switch, RTL, English fallback and plugin regression checks")
          Qt.quit()
        }
      } catch (error) { console.log("FAIL: " + error); Qt.quit() }
    }
  }
  Plugin.Panel { id: panel }
}
