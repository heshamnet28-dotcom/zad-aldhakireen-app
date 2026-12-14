/* Shows the version number from the latest GitHub release, so the footer
   never needs a manual edit. Falls back to the static number in index.html. */
(function () {
  var el = document.querySelector('p.ver');
  if (!el || !window.fetch) return;
  var api = 'https://api.github.com/repos/heshamnet28-dotcom/zad-aldhakireen-app/releases/latest';
  fetch(api, { cache: 'no-store' })
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (d) {
      if (!d) return;
      var tag = String(d.tag_name || d.name || '');
      var latest = tag.match(/[0-9][0-9.]*/);
      var current = el.textContent.match(/[0-9][0-9.]*/);
      if (!latest || !current) return;
      el.textContent = el.textContent.replace(current[0], latest[0]);
      document.documentElement.setAttribute('data-ver-src', 'github');
    })
    .catch(function () {});
})();
