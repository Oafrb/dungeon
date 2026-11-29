// Local, browser-side narrator for Wayward. Model weights stay on the player's device.
const MODEL_F16 = "Llama-3.2-1B-Instruct-q4f16_1-MLC";
const MODEL_F32 = "Llama-3.2-1B-Instruct-q4f32_1-MLC";

let engine = null;
let callback = null;
let loading = false;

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
				{ role: "system", content: `${context.rules} Keep meaning to 4 words or fewer. Keep the combined meaning and narration to 20 words maximum. Keep narration concise. Output a complete JSON object.` },
				{ role: "user", content: userMessage },
			];
			const result = await engine.chat.completions.create({
				messages,
				temperature: 0.35,
				max_tokens: 220,
				response_format: {
					type: "json_object",
					schema: JSON.stringify({
						type: "object",
						properties: {
							scene: {
								type: "string",
								enum: ["ocean", "dry", "islands", "barren", "gas", "layered_gas", "ice", "lava", "asteroid", "black_hole", "galaxy", "star"],
							},
							meaning: { type: "string" },
							narration: { type: "string" },
						},
						required: ["scene", "meaning", "narration"],
						additionalProperties: false,
					}),
				},
			});
			const choice = result.choices?.[0];
			const outputText = choice?.message?.content?.trim() || "";
			if (choice?.finish_reason === "length") {
				throw new Error("The local AI response was cut short. Please submit again.");
			}
			const output = JSON.parse(outputText);
			const allowedScenes = context.allowed_scene_keys;
			if (!allowedScenes.includes(output.scene)) throw new Error("The model selected an unavailable scene. Please try again.");
			output.meaning = limitWords(output.meaning, 4);
			const meaningWordCount = output.meaning ? output.meaning.split(/\s+/).length : 0;
			output.narration = limitWords(output.narration, 20 - meaningWordCount);
			report("reply", { ...output, word: context.answer_word });
		} catch (error) {
			report("error", { text: error instanceof Error ? error.message : String(error) });
		}
	},
};
