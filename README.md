# Wayward

Wayward is a mobile-first text adventure powered by the original [PixelPlanets Godot project](https://github.com/Deep-Fold/PixelPlanets). It loads the original procedural planet scenes and shaders directly. The editor interface is replaced by the story screen; every destination is generated at runtime with a seed derived from the player's choices.

## Worlds

The game uses the original Terran Wet, Terran Dry, Islands, No Atmosphere, Gas Giant, Layered Gas Giant, Ice World, Lava World, Asteroid, Black Hole, Galaxy, and Star scenes. The answer choices in `engine/Adventure.gd` determine which scene appears. Each answer and route produces a new seed, so the game is not limited to exported planet images.

## Experimental local AI

In the web build, players can tap **AI 700MB** to load the Llama 3.2 1B Instruct model in their browser using WebLLM. Its model files total about 705 MB; runtime memory use is estimated at 879 MB. The model runs on the player's device; the game does not send prompts to an AI server. The first load requires a supported browser with WebGPU (WebLLM lists Safari 18+ on iOS). Model files are cached by the browser when possible. Devices without WebGPU cannot use this experimental feature.

The existing questions and example answers are retained. Players submit a single word (or tap one of the example words); the AI interprets it, selects an available planet scene, and returns a short meaning and narration. The game validates the scene key and changes the planet itself. `engine/ai_web_bridge.js` contains the browser bridge; `engine/prepare_web.py` copies it into the export and injects it into the HTML page.

## Font and licenses

The game uses QuinqueFive from GGBotNet, licensed under the SIL Open Font License 1.1; the included `engine/QuinqueFive-OFL.txt` contains its license. PixelPlanets remains under its original MIT license in `engine/LICENSE`.

## Build

Open `engine/project.godot` in Godot 4.7.2 and export the `Web` preset to `web-build/index.html`, then run `python engine/prepare_web.py` from the repository root. The post-export step gives each PCK a unique URL so installed copies cannot reuse an old planet pack, and enables the service worker to activate updates immediately. The web export template is required. The build uses Godot's Web no-threads template so it does not depend on cross-origin isolation headers.

Vercel serves `web-build` as the site output. The production `main` branch is connected to Vercel for automatic deployment on each push.
