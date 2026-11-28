# Wayward

A small, mobile friendly text adventure built with plain HTML, CSS, and JavaScript. There is no build step or framework to install. Game progress is saved in the browser on the current device.

## Run locally

Open `index.html` in a browser. For service worker and install testing, serve the folder over localhost (for example, `npx serve .`).

## Deploy to Vercel

Import this GitHub repository in Vercel and deploy with the default settings. This is a static site, so no build command or output directory is needed. Each push to the connected branch will redeploy it.

## Try it on iPhone

After deployment, open the Vercel URL in Safari, tap **Share**, then **Add to Home Screen**. The app layout is designed for a phone screen and the service worker caches the app shell for later visits. Save data stays in Safari on that iPhone.

## Make the story yours

Edit the `scenes` object in `index.html` to add scenes and choices. Each choice points to another scene by its key. Update the page title, intro, and story text to fit your world.
