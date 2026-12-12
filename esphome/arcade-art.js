// Adds the artwork of the running game on top of the ESPHome web page.
// The short game name comes from the "Pic ..." text sensor; pictures are loaded by the browser.
// Add ?demo=mpatrol to the page address to preview a game without playing it.
//
// Artwork: Arcade Database by motoschifo (https://adb.arcadeitalia.net).
// Terms: credit the source and author, tell the author you use it (contact form on the site),
// and use one connection at a time. Ask for your own permission before reusing this.
(function () {
  const base = 'https://adb.arcadeitalia.net/media/mame/machines/';
  const demo = new URLSearchParams(location.search).get('demo');
  const box = document.createElement('div');
  box.style.cssText = 'font-family:system-ui,sans-serif;text-align:center;padding:10px;max-width:720px;margin:auto';
  document.body.prepend(box);
  let current = null;

  function show(name) {
    if (name === current) return;
    current = name;
    box.textContent = '';
    if (!/^[a-z0-9_]+$/i.test(name) || name === 'nothing_ingame') {
      box.textContent = 'No game running';
      return;
    }
    const top = document.createElement('div');
    const bottom = document.createElement('div');
    const credit = document.createElement('div');
    credit.textContent = 'Artwork: Arcade Database by motoschifo - adb.arcadeitalia.net';
    credit.style.cssText = 'font-size:12px;opacity:.7';
    box.append(top, bottom, credit);

    // Loaded one after the other: the site asks for one connection at a time.
    const queue = [
      [top, 'marquee', 'Marquee', 160],
      [bottom, 'ingame', 'Screenshot', 300],
      [bottom, 'cabinet', 'Cabinet', 300]
    ];
    (function next() {
      const item = queue.shift();
      if (!item || name !== current) return;
      const [parent, type, label, height] = item;
      const img = document.createElement('img');
      img.alt = label;
      img.style.cssText = 'max-width:100%;max-height:' + height + 'px;margin:4px;vertical-align:bottom';
      img.onload = next;
      img.onerror = () => {
        const note = document.createElement('div');
        note.textContent = label + ': picture not available';
        img.replaceWith(note);
        next();
      };
      parent.appendChild(img);
      img.src = base + name + '/' + type;
    })();
  }

  if (demo) { show(demo); return; }
  show('nothing_ingame');
  const source = new EventSource('/events');
  source.addEventListener('state', event => {
    const data = JSON.parse(event.data);
    const id = data.name_id || data.id || '';
    if (!/^text_sensor[\/-]pic[ _]/i.test(id)) return;
    show(String(data.value !== undefined ? data.value : data.state).trim());
  });
})();
