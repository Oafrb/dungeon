# Wayward

Wayward is a mobile-first, question-led text adventure built with the original [PixelPlanets Godot project](https://github.com/Deep-Fold/PixelPlanets). The player is trapped aboard a spaceship drifting through space. Planet, asteroid, and other exterior visuals are temporarily hidden while the story and new scenes are being developed; the game currently focuses on the ship, its memories, and the player's answers.

## Worlds and story

The original Terran Wet, Terran Dry, Islands, No Atmosphere, Gas Giant, Layered Gas Giant, Ice World, Lava World, Asteroid, Black Hole, Galaxy, and Star resources remain in the project for future scenes, but are not displayed yet. The current scan is a sparse, one-colour pixel cutaway of the ship interior that reveals from left to right against a mostly black screen. Scene backdrops switch exclusively between scan, alarm, and remembered ship. The opening follows six questions: the alarm, the first check, the computer and remembered ship, reading encrypted files, a mission plan with an unnamed destination, then a number sequence. The AI selects the closest remembered-ship sprite from the ten included in `engine/Ships`. Solving `2, 4, 8, 16, __` with `32` reveals the computer log's 10,000-year timestamp; the player's AI identity remains secret.

## Groq story API

Story turns are sent to the same-origin `/api/story` Vercel Function, which calls Groq's Chat Completions API. The Groq API key is read only on the server from `GROQ_API_KEY`; it must never be placed in browser code or committed to Git. The function validates the one-word answer and request size, accepts only the game's scene keys, constrains the response to JSON, limits replies to 20 words, and applies a best-effort per-IP request limit.

The default model is `openai/gpt-oss-20b`. Set `GROQ_MODEL` in Vercel if you want to change the model to another currently available model.

## Music

The ten supplied MP3 tracks are served as individual files from `web-build/music`, not bundled into the Godot pack. The player starts at track 1, follows the numbered order, crossfades between tracks, and loops back to track 1 after track 10. It attempts playback on page load and starts at the first tap or key press if the browser blocks autoplay. iPhone Safari requires a user gesture before it allows audible media playback, so page-load autoplay cannot be guaranteed there. The next track is preloaded during playback; all ten tracks total about 190 MB, but they are streamed in order instead of downloaded as one game file.

### Guiding the shared story

Edit [`api/story-guidelines.js`](api/story-guidelines.js) to set shared guidance for every player's AI story: tone, lore, pacing, mysteries, recurring details, or things to avoid. Keep it to narrative guidance and under 3,000 characters. Commit and push the change to `main`; Vercel applies it to all players after deployment. These guidelines are included in the server-side AI prompt, so players cannot change them by typing into the game. The fixed spaceship premise, available scenes, response format, and 20-word response limit remain enforced by the server.

The in-game Story editor saves question wording in that player's browser only. It does not edit the shared AI guidelines or change questions for other players. For shared story development, edit [`STORY_PLANNING_NOTEPAD.txt`](STORY_PLANNING_NOTEPAD.txt) in any text editor and send the edited file back; it is a plain-language planning sheet, not a strict data format. It is designed around the player questions, what each answer should reveal, continuity details, and mysteries to hold back.

To enable the API:

1. Create a Groq API key in the Groq Console. Do not paste it into the game or GitHub.
2. In Vercel, open the Wayward project's **Settings → Environment Variables** and add `GROQ_API_KEY` with that value for Production.
3. Redeploy the Production deployment. Optionally add `GROQ_MODEL` if you want a different supported model.

Groq's free plan has organization-level rate limits that can change. The function's in-memory IP limit is best-effort because serverless instances do not share memory. For a public launch, enable Vercel's managed Bot Protection challenge and add a persistent rate limiter before relying on the API at scale.

## Security

The site is static except for the story function. Player text is sent to Groq for generation; the Groq key stays server-side. The endpoint accepts same-origin POST requests only, caps body size, validates all fields, rejects unknown scenes, and never executes model output as HTML or code. It does not provide accounts, payments, or other privileged actions.

## Font and licenses

The game uses QuinqueFive from GGBotNet, licensed under the SIL Open Font License 1.1; the included `engine/QuinqueFive-OFL.txt` contains its license. PixelPlanets remains under its original MIT license in `engine/LICENSE`.

## Build

Open `engine/project.godot` in Godot 4.7.2 and export the `Web` preset to `web-build/index.html`, then run `python engine/prepare_web.py` from the repository root. The post-export step gives each PCK a unique URL so installed copies cannot reuse an old planet pack, updates the service worker cache, and copies the browser bridge into the export. The web export template is required. The build uses Godot's Web no-threads template.

Vercel serves `web-build` as the site output and deploys `api/story.js` as the same-origin serverless function. The production `main` branch is connected to Vercel for automatic deployment on each push.
