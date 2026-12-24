(() => {
  const PLAY = '<svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M6 4v16l14-8z"/></svg>';
  const stage = document.getElementById('c7-stage');
  const menu = stage.querySelector('.menu');
  const rows = menu.querySelector('.rows');
  const hint = menu.querySelector('.hint');
  const use = menu.querySelector('.use');
  let sounds = [];
  let mine = '';
  let at = 0;
  let near = false;
  let volume = 0.2;
  let playing = '';
  let open = false;
  let timers = [];
  let leaving;

  function post(name, data) {
    return fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data || {}) }).catch(() => {});
  }

  function fit() {
    const scale = Math.min(window.innerWidth / 1920, window.innerHeight / 1080);
    stage.style.width = `${window.innerWidth / scale}px`;
    stage.style.height = `${window.innerHeight / scale}px`;
    stage.style.transform = `scale(${scale})`;
  }

  function draw() {
    const picked = sounds[at];
    const used = picked.id === mine;
    [...rows.children].forEach((row, i) => {
      row.classList.toggle('on', i === at);
      const side = row.querySelector('.side');
      if (i === at && playing) side.innerHTML = `<span class="playing">${playing}</span>`;
      else side.innerHTML = sounds[i].id === mine ? 'Yours' : PLAY;
    });
    if (!picked.horn) hint.textContent = 'Everyone near your vehicle hears it.';
    else hint.textContent = near ? 'Your vehicle\'s own horn.' : 'Stand near your vehicle to hear its horn.';
    use.textContent = used ? 'In use' : 'Use this sound';
    use.classList.toggle('pri', !used);
    use.classList.toggle('off', used);
  }

  function stop() {
    timers.forEach(clearTimeout);
    timers = [];
    playing = '';
  }

  function step(word) {
    const picked = sounds[at];
    if (picked.horn) post('previewHorn', { locked: word === 'Lock' });
    else window.postMessage({ action: 'playSound', src: word === 'Lock' ? picked.lock : picked.unlock, volume }, '*');
    playing = word;
    draw();
  }

  function pick(index) {
    stop();
    at = (index + sounds.length) % sounds.length;
    rows.children[at].scrollIntoView({ block: 'nearest' });
    if (sounds[at].horn && !near) return draw();
    step('Lock');
    timers = [setTimeout(() => step('Unlock'), 1000), setTimeout(() => { playing = ''; draw(); }, 1900)];
  }

  function save() {
    if (sounds[at].id === mine) return;
    mine = sounds[at].id;
    post('pickSound', { id: mine });
    draw();
  }

  function close() {
    if (!open) return;
    open = false;
    stop();
    post('closeMenu');
    menu.classList.add('leaving');
    leaving = setTimeout(() => { stage.hidden = true; }, 200);
  }

  function show(data) {
    clearTimeout(leaving);
    sounds = data.sounds;
    mine = data.mine;
    near = !!data.near;
    volume = data.volume;
    at = Math.max(0, sounds.findIndex((sound) => sound.id === mine));
    document.documentElement.classList.toggle('c7-light', data.theme === 'light');
    rows.replaceChildren(...sounds.map((sound, i) => {
      const row = document.createElement('button');
      row.className = 'row';
      row.innerHTML = '<span class="number"></span><span class="name"></span><span class="side"></span>';
      row.querySelector('.number').textContent = i + 1;
      row.querySelector('.name').textContent = sound.name;
      row.onclick = () => pick(i);
      return row;
    }));
    menu.classList.remove('leaving');
    stage.hidden = false;
    open = true;
    fit();
    draw();
    rows.children[at].scrollIntoView({ block: 'nearest' });
  }

  use.onclick = save;
  menu.querySelector('.close').onclick = close;
  window.addEventListener('resize', fit);
  window.addEventListener('message', (event) => {
    const data = event.data || {};
    if (data.action === 'openMenu' && data.sounds && data.sounds.length) show(data);
    if (data.action === 'closeMenu') close();
    if (data.action === 'nearVehicle' && open) { near = !!data.near; draw(); }
  });
  document.addEventListener('keydown', (event) => {
    if (!open) return;
    if (event.key === 'ArrowUp') pick(at - 1);
    else if (event.key === 'ArrowDown') pick(at + 1);
    else if (event.key === 'Enter') save();
    else if (event.key === 'Escape') close();
    else return;
    event.preventDefault();
  });
})();
