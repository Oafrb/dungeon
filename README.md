# Wayward

A tiny, mobile friendly pixel adventure built with plain HTML, CSS, and JavaScript. The planet sprites in `assets/worlds/` were exported from PixelPlanets. There is no build step or framework to install. Game progress is saved in the browser on the current device.

## Run locally

Open `index.html` in a browser. For service worker and install testing, serve the folder over localhost (for example, `npx serve .`).

## Deploy to Vercel

Import this GitHub repository in Vercel and deploy with the default settings. This is a static site, so no build command or output directory is needed. Each push to the connected branch will redeploy it.

## Try it on iPhone

After deployment, open the Vercel URL in Safari, tap **Share**, then **Add to Home Screen**. The app layout is designed for a phone screen and the service worker caches the app shell for later visits. Save data stays in Safari on that iPhone.

## Make the story yours

Edit the `worlds` object in `index.html` to change a planet's name, description, art, and travel routes. Add a new world by exporting another PNG from PixelPlanets into `assets/worlds/`, then add its key to the map choices and other worlds' routes. Add the new image path to `sw.js` so it is available offline.
