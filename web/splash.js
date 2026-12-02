// Retire the splash once Flutter has produced its first frame. Watching for
// the engine's view element is independent of the loader, so this works
// however the app is booted.
//
// External file (not an inline <script>) so the CSP can stay free of
// 'unsafe-inline'.
(function () {
  var splash = document.getElementById('splash');
  var done = false;
  function hide() {
    if (done) return;
    done = true;
    splash.classList.add('gone');
    setTimeout(function () { splash.remove(); }, 600);
  }
  if (document.querySelector('flutter-view')) { hide(); return; }
  new MutationObserver(function () {
    if (document.querySelector('flutter-view')) hide();
  }).observe(document.body, { childList: true, subtree: true });
  // Never trap the user behind a splash if the engine fails to start.
  // 60s, not 20: on a throttled connection the app itself can take half
  // a minute to download, and cutting the splash out early leaves a white
  // page — strictly worse than the splash we were trying to replace.
  setTimeout(hide, 60000);
})();
