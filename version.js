/* The landing page reads the current release from GitHub, so nothing here
   has to be edited when a new version ships. Version, APK size, last-updated
   date and the APK's sha256 all come from the latest release.
   If the API cannot be reached, the numbers already written in index.html
   stay as they are and <html data-ver-src="static"> records that. */
(function () {
  var root = document.documentElement;
  var api = 'https://api.github.com/repos/heshamnet28-dotcom/zad-aldhakireen-app/releases/latest';
  var DIGITS = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  var MONTHS = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
                'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

  function ar(value) {
    return String(value).replace(/[0-9]/g, function (d) { return DIGITS[+d]; });
  }

  function set(selector, text) {
    var els = document.querySelectorAll(selector);
    for (var i = 0; i < els.length; i++) els[i].textContent = text;
  }

  function apply(rel) {
    var ver = (String(rel.tag_name || rel.name || '').match(/[0-9]+(\.[0-9]+)*/) || [])[0];
    if (!ver) return false;

    set('.rv-v', ver);

    var asset = (rel.assets || [])[0] || null;

    if (asset && asset.size) {
      set('.rv-sz', ar(Math.round(asset.size / 1048576)) + ' ميجا');
    }

    if (rel.published_at) {
      var when = new Date(rel.published_at);
      if (!isNaN(when.getTime())) {
        /* shown in the app owner's time (Riyadh, UTC+3, no daylight saving) */
        var riyadh = new Date(when.getTime() + 3 * 3600 * 1000);
        set('.rv-upd', ar(riyadh.getUTCDate()) + ' ' + MONTHS[riyadh.getUTCMonth()] +
            ' ' + ar(riyadh.getUTCFullYear()));
      }
    }

    var digest = asset && asset.digest ? String(asset.digest).replace(/^sha256:/, '') : '';
    if (/^[a-f0-9]{64}$/.test(digest)) {
      set('.rv-sha', digest);
    } else {
      /* a hash we could not read is worse than no hash */
      var lines = document.querySelectorAll('.hash');
      for (var i = 0; i < lines.length; i++) lines[i].hidden = true;
    }

    root.setAttribute('data-ver', ver);
    root.setAttribute('data-ver-src', 'github');
    return true;
  }

  function fallback() {
    root.setAttribute('data-ver-src', 'static');
  }

  if (!window.fetch) { fallback(); return; }

  fetch(api, { cache: 'no-store' })
    .then(function (res) { return res.ok ? res.json() : null; })
    .then(function (rel) {
      if (!rel || !apply(rel)) fallback();
    })
    .catch(fallback);
})();
