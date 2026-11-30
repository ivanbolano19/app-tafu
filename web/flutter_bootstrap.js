{{flutter_js}}
{{flutter_build_config}}

(function () {
  function removeSplash() {
    var splash = document.getElementById('tafu-splash');
    if (splash) splash.remove();
  }

  function showBootError(err) {
    var splash = document.getElementById('tafu-splash');
    if (splash) {
      splash.innerHTML =
        '<div style="max-width:440px;padding:20px;border-radius:14px;background:#eee5da;color:#802514;font-family:system-ui,sans-serif">' +
        '<strong>No se pudo iniciar Tafu en el navegador.</strong><br><br>' +
        String(err && err.message ? err.message : err) +
        '</div>';
    }
  }

  _flutter.loader.load({
    config: {
      canvasKitBaseUrl: '/canvaskit/',
    },
    onEntrypointLoaded: async function (engineInitializer) {
      try {
        var appRunner = await engineInitializer.initializeEngine({
          canvasKitBaseUrl: '/canvaskit/',
        });
        await appRunner.runApp();
        removeSplash();
      } catch (err) {
        console.error('Tafu bootstrap error:', err);
        showBootError(err);
      }
    },
  });
})();
