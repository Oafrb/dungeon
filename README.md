# Wayward

Wayward is a mobile-first text adventure powered by the original [PixelPlanets Godot project](https://github.com/Deep-Fold/PixelPlanets). It loads the original procedural planet scenes and shaders directly. The editor interface is replaced by the story screen; every destination is generated at runtime with a seed derived from the player's choices.

## Worlds

The game uses the original Terran Wet, Terran Dry, Islands, No Atmosphere, Gas Giant, Layered Gas Giant, Ice World, Lava World, Asteroid, Black Hole, Galaxy, and Star scenes. The answer choices in `engine/Adventure.gd` determine which scene appears. Each answer and route produces a new seed, so the game is not limited to exported planet images.

## Font and licenses

The game uses QuinqueFive from GGBotNet, licensed under the SIL Open Font License 1.1; the included `engine/QuinqueFive-OFL.txt` contains its license. PixelPlanets remains under its original MIT license in `engine/LICENSE`.

## Build

Open `engine/project.godot` in Godot 4.7.2 and export the `Web` preset to `web-build/index.html`, then run `python engine/prepare_web.py` from the repository root. The post-export step gives each PCK a unique URL so installed copies cannot reuse an old planet pack, and enables the service worker to activate updates immediately. The web export template is required. The build uses Godot's Web no-threads template so it does not depend on cross-origin isolation headers.

Vercel serves `web-build` as the site output. The production `main` branch is connected to Vercel for automatic deployment on each push.
