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
