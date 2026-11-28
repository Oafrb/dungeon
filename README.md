# Wayward

A mobile-first pixel text adventure. The opening questions shape a traveller profile. The game then generates each destination as the story continues.

## PixelPlanets engine

`pixelplanets-engine.js` is an in-browser Canvas 2D port of the procedural noise, sphere projection, and layered palette approach from [Deep-Fold's PixelPlanets](https://github.com/Deep-Fold/PixelPlanets). It builds each world at runtime from the player's answer profile and a changing seed. The game adds its own living ocean, mineral-rich world, greenworld, singularity, and asteroid-field layers, so destinations are not fixed exported sprites.

Deep-Fold's original PixelPlanets is MIT licensed. Its license is included in `third_party/PixelPlanets-LICENSE`.

## Run locally

Serve this folder over localhost (for example, `npx serve .`) so the service worker can cache the app. The site has no build step or external runtime dependencies.

## Deploy

The `main` branch is connected to Vercel. Pushing commits to `main` deploys the new game to production.

## Make the game yours

Edit the questions and answer profiles in `game.js`. Add a visual profile or tune planet colors, terrain noise, lighting, and asteroid generation in `pixelplanets-engine.js`.
