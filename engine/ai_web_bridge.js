// Same-origin bridge to the Groq-backed Vercel function.
// The Groq API key is never sent to or included in the browser.
let callback = null;

function report(type, extra = {}) {
	if (typeof callback === "function") callback(JSON.stringify({ type, ...extra }));
}

function limitWords(value, limit) {
	return String(value ?? "").trim().split(/\s+/).filter(Boolean).slice(0, limit).join(" ");
}

window.waywardSetGodotCallback = (godotCallback) => {
	callback = godotCallback;
};

window.waywardAI = {
	async respond(serializedContext) {
		try {
			const context = JSON.parse(serializedContext);
			const response = await fetch("/api/story", {
				method: "POST",
				credentials: "same-origin",
				headers: { "Content-Type": "application/json" },
				body: JSON.stringify(context),
			});
			const result = await response.json().catch(() => ({}));
			if (!response.ok) {
				throw new Error(result.error || "The story service is unavailable. Please try again.");
			}
			result.meaning = limitWords(result.meaning, 4);
			const meaningWords = result.meaning ? result.meaning.split(/\s+/).length : 0;
			result.narration = limitWords(result.narration, 20 - meaningWords);
			report("reply", { ...result, word: context.answer_word });
		} catch (error) {
			report("error", { text: error instanceof Error ? error.message : "The story service is unavailable." });
		}
	},
};

const albumTracks = Array.from({ length: 10 }, (_, index) => `/music/track-${String(index + 1).padStart(2, "0")}.mp3`);
const CROSSFADE_SECONDS = 4;
const MUSIC_VOLUME = 0.48;
const audioPlayers = [new Audio(), new Audio()];
let audioContext = null;
let gainNodes = [];
let activeSlot = 0;
let activeTrack = 0;
let albumStarted = false;
let startPending = false;
let gestureRetryPending = false;
let crossfadePending = false;

function setMusicGain(slot, target, seconds) {
	const now = audioContext?.currentTime ?? 0;
	if (gainNodes[slot]) {
		const gain = gainNodes[slot].gain;
		gain.cancelScheduledValues(now);
		gain.setValueAtTime(gain.value, now);
		gain.linearRampToValueAtTime(target, now + seconds);
	} else {
		fadeElementVolume(audioPlayers[slot], target, seconds);
	}
}

function fadeElementVolume(player, target, seconds) {
	const initial = player.volume;
	const start = performance.now();
	const duration = Math.max(1, seconds * 1000);
	function step(now) {
		const amount = Math.min(1, (now - start) / duration);
		try {
			player.volume = initial + (target - initial) * amount;
		} catch {
			return;
		}
		if (amount < 1) requestAnimationFrame(step);
	}
	requestAnimationFrame(step);
}

function loadAlbumTrack(slot, index) {
	const player = audioPlayers[slot];
	player.pause();
	player.src = albumTracks[index];
	player.dataset.albumIndex = String(index);
	player.preload = "auto";
	player.load();
}

function nextTrackIndex() {
	return (activeTrack + 1) % albumTracks.length;
}

function prepareNextTrack() {
	const nextSlot = 1 - activeSlot;
	if (Number(audioPlayers[nextSlot].dataset.albumIndex) !== nextTrackIndex()) {
		loadAlbumTrack(nextSlot, nextTrackIndex());
	}
}

function beginCrossfade() {
	if (crossfadePending || !albumStarted) return;
	const outgoingSlot = activeSlot;
	const incomingSlot = 1 - outgoingSlot;
	const incoming = audioPlayers[incomingSlot];
	if (Number(incoming.dataset.albumIndex) !== nextTrackIndex() || incoming.readyState < HTMLMediaElement.HAVE_CURRENT_DATA) return;
	crossfadePending = true;
	incoming.currentTime = 0;
	incoming.play().then(() => {
		setMusicGain(outgoingSlot, 0, CROSSFADE_SECONDS);
		setMusicGain(incomingSlot, MUSIC_VOLUME, CROSSFADE_SECONDS);
		window.setTimeout(() => {
			audioPlayers[outgoingSlot].pause();
			audioPlayers[outgoingSlot].currentTime = 0;
			activeSlot = incomingSlot;
			activeTrack = nextTrackIndex();
			crossfadePending = false;
			prepareNextTrack();
		}, CROSSFADE_SECONDS * 1000);
	}).catch(() => {
		crossfadePending = false;
	});
}

function advanceAtEnd(endedSlot) {
	if (!albumStarted || crossfadePending || endedSlot !== activeSlot) return;
	const incomingSlot = 1 - activeSlot;
	const incoming = audioPlayers[incomingSlot];
	if (Number(incoming.dataset.albumIndex) !== nextTrackIndex()) loadAlbumTrack(incomingSlot, nextTrackIndex());
	incoming.play().then(() => {
		setMusicGain(endedSlot, 0, 1.5);
		setMusicGain(incomingSlot, MUSIC_VOLUME, 1.5);
		activeSlot = incomingSlot;
		activeTrack = nextTrackIndex();
		prepareNextTrack();
	}).catch(() => {});
}

async function startAlbum(userGesture = false) {
	if (albumStarted) return;
	if (startPending) {
		if (userGesture) gestureRetryPending = true;
		return;
	}
	if (audioContext && audioContext.state !== "running") {
		if (!userGesture) {
			audioContext.resume().then(() => {
				if (audioContext.state === "running") startAlbum();
			}).catch(() => {});
			return;
		}
		audioContext.resume().catch(() => {});
	}
	startPending = true;
	try {
		await audioPlayers[0].play();
		albumStarted = true;
		activeSlot = 0;
		activeTrack = 0;
		setMusicGain(0, MUSIC_VOLUME, 3);
		prepareNextTrack();
		report("music", { state: "playing" });
	} catch {
		// Browsers that block autoplay will retry after the first player gesture.
		report("music", { state: "blocked" });
	} finally {
		startPending = false;
		if (gestureRetryPending && !albumStarted) {
			gestureRetryPending = false;
			startAlbum(true);
		}
	}
}

function unlockAlbumAudio() {
	startAlbum(true);
}

function setupAlbumAudio() {
	for (const player of audioPlayers) {
		player.crossOrigin = "anonymous";
		player.volume = 0;
	player.addEventListener("timeupdate", () => {
			if (!albumStarted || crossfadePending || player !== audioPlayers[activeSlot] || !Number.isFinite(player.duration)) return;
			if (player.duration - player.currentTime <= CROSSFADE_SECONDS) beginCrossfade();
		});
		player.addEventListener("canplay", () => {
			if (player === audioPlayers[activeSlot]) return;
			const active = audioPlayers[activeSlot];
			if (albumStarted && Number.isFinite(active.duration) && active.duration - active.currentTime <= CROSSFADE_SECONDS) beginCrossfade();
		});
		player.addEventListener("ended", () => advanceAtEnd(audioPlayers.indexOf(player)));
	}
	const AudioContextClass = window.AudioContext || window.webkitAudioContext;
	if (AudioContextClass) {
		try {
			audioContext = new AudioContextClass();
			gainNodes = audioPlayers.map((player) => {
				const source = audioContext.createMediaElementSource(player);
				const gain = audioContext.createGain();
				gain.gain.value = 0;
				source.connect(gain);
				gain.connect(audioContext.destination);
				return gain;
			});
			audioPlayers.forEach((player) => { player.volume = 1; });
		} catch {
			audioContext = null;
			gainNodes = [];
			audioPlayers.forEach((player) => { player.volume = 0; });
		}
	}
	loadAlbumTrack(0, 0);
	loadAlbumTrack(1, 1);
	document.addEventListener("pointerdown", unlockAlbumAudio, { capture: true });
	document.addEventListener("touchend", unlockAlbumAudio, { capture: true });
	document.addEventListener("keydown", unlockAlbumAudio, { capture: true });
	document.addEventListener("visibilitychange", () => {
		if (document.visibilityState === "visible") {
			if (audioContext?.state !== "running") audioContext?.resume().catch(() => {});
			if (!albumStarted) startAlbum();
		}
	});
	if (document.visibilityState === "visible") startAlbum();
}

window.waywardMusic = { start: unlockAlbumAudio };
if (document.readyState === "complete") setupAlbumAudio();
else window.addEventListener("load", setupAlbumAudio, { once: true });
