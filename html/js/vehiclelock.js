(() => {
  const context = new AudioContext();
  const sounds = new Map();
  const spaces = {};

  function load(src) {
    if (!sounds.has(src)) {
      const loading = fetch(src)
        .then((response) => {
          if (!response.ok) throw new Error(`${src} was not found`);
          return response.arrayBuffer();
        })
        .then((data) => context.decodeAudioData(data));
      loading.catch((error) => {
        sounds.delete(src);
        console.error(`[C7 Vehicle Lock] ${error.message}`);
      });
      sounds.set(src, loading);
    }
    return sounds.get(src);
  }

  function space(indoor) {
    const key = indoor ? 'indoor' : 'outdoor';
    if (spaces[key]) return spaces[key];
    const rate = context.sampleRate;
    const length = Math.floor(rate * (indoor ? 1.5 : 1.1));
    const buffer = context.createBuffer(2, length, rate);
    const bounces = indoor
      ? [[0.017, 0.8], [0.031, 0.7], [0.049, 0.55]]
      : [[0.085, 0.9], [0.163, 0.6], [0.287, 0.4], [0.421, 0.22]];
    for (let side = 0; side < 2; side += 1) {
      const wave = buffer.getChannelData(side);
      let soft = 0;
      for (let i = Math.floor(rate * (indoor ? 0.012 : 0.06)); i < length; i += 1) {
        const t = i / rate;
        soft += (Math.random() * 2 - 1 - soft) * (indoor ? 0.45 : 0.25);
        wave[i] = soft * Math.exp(-t * (indoor ? 4.2 : 6)) * (indoor ? 0.3 : 0.07);
      }
      for (const [at, level] of bounces) {
        const start = Math.floor(rate * at * (side ? 1.06 : 1));
        for (let i = 0; i < 60; i += 1) wave[start + i] += level * Math.exp(-i / 12) * 0.25;
      }
    }
    spaces[key] = buffer;
    return buffer;
  }

  async function play(data) {
    const buffer = await load(data.src);
    if (context.state !== 'running') await context.resume();
    const source = new AudioBufferSourceNode(context, { buffer });
    const filter = new BiquadFilterNode(context, { type: 'lowpass', frequency: data.cutoff || 20000 });
    const pan = new StereoPannerNode(context, { pan: Math.max(-1, Math.min(1, data.pan || 0)) });
    const gain = new GainNode(context, { gain: Math.max(0, Math.min(1, data.volume)) });
    source.connect(filter).connect(pan).connect(gain).connect(context.destination);
    if (data.echo > 0) {
      const echo = new ConvolverNode(context, { buffer: space(data.indoor) });
      const level = new GainNode(context, { gain: Math.min(1, data.echo) });
      filter.connect(echo).connect(level).connect(context.destination);
    }
    source.start();
  }

  window.addEventListener('message', (event) => {
    const data = event.data || {};
    if (data.action === 'playSound' && data.src) play(data).catch(() => {});
  });
})();
