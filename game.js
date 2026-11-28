(() => {
  'use strict';

  const SAVE_KEY = 'wayward-personality-save-v1';
  const profiles = ['life', 'minerals', 'singularity', 'drifter', 'home'];
  const profileInfo = {
    life: { kind: 'LIVING OCEAN', names: ['Pelagos', 'Luma Deep', 'Orison Tide', 'Morrowsea'], stories: ['A living ocean answers your beacon in pulses of blue light. Something beneath the clouds is answering back.', 'Currents of light cross a deep green sea. Tiny signals gather around your ship like curious lanterns.', 'The planet is alive with quiet movement. A chorus rises from the water as you draw near.'] },
    minerals: { kind: 'MINERAL WORLD', names: ['Ferrum', 'Goldwake', 'Veyra Ore', 'Shardfall'], stories: ['Bright seams cut through a world of dark stone. Your instruments find more mineral signatures than they can count.', 'The surface glitters with rare deposits. Beneath the crust, a slow pulse moves from vein to vein.', 'A metallic world turns below, its mountains laced with crystal and ore. One ridge is rich enough to change a life.'] },
    singularity: { kind: 'GRAVITY WELL', names: ['Eventide', 'The Maw', 'Null Horizon', 'Vesper Deep'], stories: ['A black hole bends the stars into a bright, broken ring. The signal seems to come from the place where light disappears.', 'Space folds toward a dark centre. Your instruments cannot agree on how far away it is.', 'A black horizon opens in the distance. Behind it, the stars appear to move in the wrong direction.'] },
    drifter: { kind: 'ASTEROID FIELD', names: ['Scatterline', 'The Drift', 'Bonefield', 'Rook Belt'], stories: ['A field of broken worlds drifts through the dark. One small rock carries a signal; another carries a name scratched into its hull.', 'Hundreds of asteroids roll past, full of ice, metal, and forgotten things. The gaps between them form a path.', 'A loose belt of stone and salvage circles a quiet star. Something is steering the largest fragments.'] },
    home: { kind: 'GREENWORLD', names: ['Hearth', 'Verdant Reach', 'Aster Vale', 'New Bloom'], stories: ['Blue rivers braid through a green world. The air looks calm, the land generous, and the horizon wide enough to begin again.', 'A warm planet turns beneath a veil of cloud. Your ship marks three places where a small settlement could take root.', 'A quiet green world waits below. Forests, fresh water, and a long daylight make it feel almost familiar.'] }
  };

  const questions = [
    {
      eyebrow: 'FIRST SIGNAL · 01 / 03',
      title: 'A voice breaks through the static.',
      copy: 'You have one clear channel before it fades. What do you do?',
      answers: [
        ['LISTEN', 'Answer the voice and wait for a reply.', 'life'],
        ['SURVEY', 'Scan the signal for valuable materials.', 'minerals'],
        ['FOLLOW', 'Steer toward the impossible pull.', 'singularity'],
        ['SALVAGE', 'Search the debris for a way through.', 'drifter'],
        ['SETTLE', 'Look for a world that could become home.', 'home']
      ]
    },
    {
      eyebrow: 'FIRST SIGNAL · 02 / 03',
      title: 'The signal changes as you get closer.',
      copy: 'Which part catches your attention?',
      answers: [
        ['LIFE', 'A pattern that sounds almost like a greeting.', 'life'],
        ['RESOURCES', 'A deep seam of rare elements below the surface.', 'minerals'],
        ['MYSTERY', 'A star bending around a patch of empty space.', 'singularity'],
        ['FREEDOM', 'A drifting trail with no marked destination.', 'drifter'],
        ['SHELTER', 'A calm orbit with air, water, and room to grow.', 'home']
      ]
    },
    {
      eyebrow: 'FIRST SIGNAL · 03 / 03',
      title: 'Your ship asks for a heading.',
      copy: 'There is no wrong answer. Which future feels like yours?',
      answers: [
        ['CONNECT', 'Meet whoever is calling from the water.', 'life'],
        ['PROSPER', 'Find the richest mineral field and map it.', 'minerals'],
        ['EXPLORE', 'Cross the event horizon and see what waits.', 'singularity'],
        ['WANDER', 'Follow the asteroid trail until it ends.', 'drifter'],
        ['BELONG', 'Find a green world and make a beginning.', 'home']
      ]
    }
  ];

  const nextActions = [
    ['COMMUNICATE', 'Send a reply and look for life.', 'life'],
    ['GATHER', 'Scan for minerals and useful materials.', 'minerals'],
    ['EXPLORE', 'Follow the gravity well into the unknown.', 'singularity'],
    ['DRIFT', 'Cut through the asteroid field and see what turns up.', 'drifter'],
    ['MAKE A HOME', 'Search for a safe, living world.', 'home']
  ];

  const $ = id => document.getElementById(id);
  const state = { scores: Object.fromEntries(profiles.map(profile => [profile, 0])), answers: [], runSeed: 1, worldCount: 0, currentProfile: null, currentWorld: null, questionIndex: 0 };

  function hash(value) {
    let result = 2166136261;
    for (const char of String(value)) result = Math.imul(result ^ char.charCodeAt(0), 16777619);
    return result >>> 0;
  }

  function save() {
    try { localStorage.setItem(SAVE_KEY, JSON.stringify(state)); } catch { /* Private browsing can disable storage. */ }
  }

  function restore() {
    try {
      const saved = JSON.parse(localStorage.getItem(SAVE_KEY));
      if (!saved || !saved.scores || !profiles.includes(saved.currentProfile)) return false;
      for (const profile of profiles) state.scores[profile] = Number(saved.scores[profile]) || 0;
      state.answers = Array.isArray(saved.answers) ? saved.answers : [];
      state.runSeed = Number(saved.runSeed) || 1;
      state.worldCount = Number(saved.worldCount) || 1;
      state.currentProfile = saved.currentProfile;
      state.currentWorld = Number(saved.currentWorld) || state.runSeed;
      state.questionIndex = 0;
      return true;
    } catch { return false; }
  }

  function setScreen(screen) {
    $('splash').classList.toggle('hidden', screen !== 'splash');
    $('play').classList.toggle('hidden', screen !== 'play');
    window.scrollTo(0, 0);
  }

  function showCanvas(type, seed) {
    const old = $('planet');
    const next = PixelPlanets.generate(type, seed);
    next.id = 'planet';
    next.className = '';
    next.setAttribute('role', 'img');
    next.setAttribute('aria-label', `Procedurally generated ${profileInfo[type].kind.toLowerCase()}`);
    old.replaceWith(next);
    const splashOld = $('splashPlanet');
    const splashNext = PixelPlanets.generate(type, seed);
    splashNext.id = 'splashPlanet';
    splashNext.className = 'splash-art';
    splashNext.setAttribute('aria-hidden', 'true');
    splashOld.replaceWith(splashNext);
  }

  function showQuestion(index) {
    const question = questions[index];
    if (!question) return revealWorld();
    state.questionIndex = index;
    $('eyebrow').textContent = question.eyebrow;
    $('heading').textContent = question.title;
    $('copy').textContent = question.copy;
    $('coordinates').textContent = `SIGNAL TRACE · ${String(index + 1).padStart(2, '0')}`;
    $('history').textContent = 'YOUR ANSWERS SHAPE THE WORLDS AHEAD';
    renderAnswers(question.answers, profile => {
      state.scores[profile] += 2;
      state.answers.push(profile);
      const next = index + 1;
      save();
      if (next < questions.length) showQuestion(next);
      else revealWorld();
    });
    showCanvas('life', hash(`${state.runSeed}:signal:${index}`));
    setScreen('play');
    save();
  }

  function renderAnswers(options, onChoose) {
    const container = $('answers');
    container.replaceChildren();
    for (const [label, description, profile] of options) {
      const button = document.createElement('button');
      button.className = 'answer';
      const strong = document.createElement('strong');
      strong.textContent = label;
      button.append(strong, document.createTextNode(description));
      button.addEventListener('click', () => onChoose(profile));
      container.append(button);
    }
  }

  function pickProfile() {
    const max = Math.max(...profiles.map(profile => state.scores[profile]));
    const leaders = profiles.filter(profile => state.scores[profile] === max);
    for (let i = state.answers.length - 1; i >= 0; i--) if (leaders.includes(state.answers[i])) return state.answers[i];
    return leaders[state.runSeed % leaders.length];
  }

  function describe(profile, seed, count) {
    const info = profileInfo[profile];
    const name = info.names[seed % info.names.length];
    const story = info.stories[Math.floor(seed / 13) % info.stories.length];
    return { name, story, label: info.kind };
  }

  function renderWorld(profile, seed) {
    const place = describe(profile, seed, state.worldCount);
    state.currentProfile = profile;
    state.currentWorld = seed;
    $('eyebrow').textContent = `WORLD ${String(state.worldCount).padStart(2, '0')} · ${place.label}`;
    $('heading').textContent = place.name;
    $('copy').textContent = place.story;
    $('coordinates').textContent = `SECTOR ${String(seed % 90 + 10).padStart(2, '0')} · ${String((seed >>> 8) % 90 + 10).padStart(2, '0')}`;
    $('history').textContent = `SIGNALS FOLLOWED: ${state.answers.length} · YOUR WORLD IS GENERATED FROM YOUR CHOICES`;
    renderAnswers(nextActions, profileChoice => {
      state.scores[profileChoice] += 8;
      state.answers.push(profileChoice);
      save();
      revealWorld();
    });
    showCanvas(profile, seed);
    setScreen('play');
    save();
  }

  function revealWorld() {
    const profile = pickProfile();
    const seed = hash(`${state.runSeed}:${state.answers.join('-')}:${state.worldCount}`);
    state.worldCount += 1;
    renderWorld(profile, seed);
  }

  function newJourney() {
    for (const profile of profiles) state.scores[profile] = 0;
    state.answers = [];
    state.runSeed = hash(`${Date.now()}:${Math.random()}`);
    state.worldCount = 0;
    state.currentProfile = null;
    state.currentWorld = null;
    state.questionIndex = 0;
    showQuestion(0);
  }

  $('startJourney').addEventListener('click', newJourney);
  const openingPlanet = PixelPlanets.generate('life', 24061);
  openingPlanet.id = 'splashPlanet';
  openingPlanet.className = 'splash-art';
  $('splashPlanet').replaceWith(openingPlanet);
  const previewPlanet = PixelPlanets.generate('life', 92741);
  previewPlanet.id = 'planet';
  $('planet').replaceWith(previewPlanet);
  if (restore()) renderWorld(state.currentProfile, state.currentWorld);
})();
