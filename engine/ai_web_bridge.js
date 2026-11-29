// Local, browser-side narrator for Wayward. Model weights stay on the player's device.
const MODEL_F16 = "Llama-3.2-1B-Instruct-q4f16_1-MLC";
const MODEL_F32 = "Llama-3.2-1B-Instruct-q4f32_1-MLC";

let engine = null;
let callback = null;
let loading = false;
let conversation = [];

function report(type, extra = {}) {
	if (typeof callback === "function") callback(JSON.stringify({ type, ...extra }));
}

window.waywardSetGodotCallback = (godotCallback) => {
	callback = godotCallback;
};

window.waywardAI = {
	async load() {
		if (engine || loading) return;
		loading = true;
		try {
			if (!navigator.gpu) throw new Error("This browser does not support WebGPU local AI.");
			const adapter = await navigator.gpu.requestAdapter();
			if (!adapter) throw new Error("This device could not start WebGPU.");
			const model = adapter.features.has("shader-f16") ? MODEL_F16 : MODEL_F32;
			const { CreateMLCEngine } = await import("https://esm.sh/@mlc-ai/web-llm@0.2.89");
			engine = await CreateMLCEngine(model, {
				initProgressCallback: (progress) => {
					report("progress", {
						progress: Number(progress?.progress ?? 0),
						text: String(progress?.text ?? "Downloading local AI model..."),
					});
				},
			});
			loading = false;
			report("ready");
		} catch (error) {
			loading = false;
			report("error", { text: error instanceof Error ? error.message : String(error) });
		}
	},
	async respond(serializedContext) {
		if (!engine) {
			report("error", { text: "Load the local AI model first." });
			return;
		}
		try {
			const context = JSON.parse(serializedContext);
			const userMessage = JSON.stringify(context);
			const messages = [
				{ role: "system", content: context.rules },
				...conversation,
				{ role: "user", content: userMessage },
			];
			const result = await engine.chat.completions.create({
				messages,
				temperature: 0.8,
				max_tokens: 150,
			});
			const text = result.choices?.[0]?.message?.content?.trim() || "The silence stretches. Try another action.";
			conversation.push({ role: "user", content: userMessage }, { role: "assistant", content: text });
			if (conversation.length > 12) conversation = conversation.slice(-12);
			report("reply", { text });
		} catch (error) {
			report("error", { text: error instanceof Error ? error.message : String(error) });
		}
	},
};
