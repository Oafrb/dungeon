"""Post-process the Godot Web export for reliable installed-app updates."""

from __future__ import annotations

import hashlib
import re
import shutil
from pathlib import Path


REPO = Path(__file__).resolve().parent.parent
WEB = REPO / "web-build"
AI_BRIDGE = Path(__file__).resolve().parent / "ai_web_bridge.js"


def main() -> None:
	page_path = WEB / "index.html"
	pack_path = WEB / "index.pck"
	worker_path = WEB / "index.service.worker.js"

	page = page_path.read_text(encoding="utf-8")
	bridge_target = WEB / "ai_web_bridge.js"
	shutil.copyfile(AI_BRIDGE, bridge_target)
	bridge_tag = '<script type="module" src="ai_web_bridge.js"></script>'
	if bridge_tag not in page:
		page = page.replace("\t\t<script src=\"index.js\"></script>", f"\t\t{bridge_tag}\n\t\t<script src=\"index.js\"></script>", 1)
	pack = pack_path.read_bytes()
	versioned_pack = f"wayward-{hashlib.sha256(pack).hexdigest()[:12]}.pck"
	bridge_version = hashlib.sha256(AI_BRIDGE.read_bytes()).hexdigest()[:8]
	for previous_pack in WEB.glob("wayward-*.pck"):
		if previous_pack.name != versioned_pack:
			previous_pack.unlink()
	shutil.copyfile(pack_path, WEB / versioned_pack)
	page, count = re.subn(
		r'("executable":"index")(?:,"mainPack":"[^"]+")*',
		rf'\1,"mainPack":"{versioned_pack}"',
		page,
		count=1,
	)
	if count != 1:
		raise RuntimeError("Could not set the versioned PCK name in GODOT_CONFIG")
	page, size_count = re.subn(
		r'("fileSizes":\{"index\.pck":)\d+',
		lambda match: f"{match.group(1)}{len(pack)}",
		page,
		count=1,
	)
	if size_count != 1:
		raise RuntimeError("Could not update the exported PCK size in GODOT_CONFIG")
	page_path.write_text(page, encoding="utf-8", newline="\n")

	worker = worker_path.read_text(encoding="utf-8")
	worker, version_count = re.subn(
		r"const CACHE_VERSION = '[^']+';",
		f"const CACHE_VERSION = '{versioned_pack}-{bridge_version}';",
		worker,
		count=1,
	)
	if version_count != 1:
		raise RuntimeError("Could not update the service-worker cache version")
	def add_bridge_to_cache(match: re.Match[str]) -> str:
		cached_files = re.findall(r'"[^"]+"', match.group(1))
		cached_files = [item for item in cached_files if item != '"ai_web_bridge.js"']
		cached_files.insert(cached_files.index('"index.html"') + 1, '"ai_web_bridge.js"')
		return "const CACHED_FILES = [" + ",".join(cached_files) + "];"
	worker, cache_count = re.subn(r"const CACHED_FILES = \[([^\]]*)\];", add_bridge_to_cache, worker, count=1)
	if cache_count != 1:
		raise RuntimeError("Could not add the AI bridge to the service-worker cache")
	old_install = "event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));"
	new_install = "event.waitUntil(Promise.all([caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)), self.skipWaiting()]));"
	if old_install in worker:
		worker = worker.replace(old_install, new_install, 1)
	elif "self.skipWaiting()" not in worker:
		raise RuntimeError("Could not enable immediate service-worker activation")

	old_activate_tail = "return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}));"
	old_navigating_activate_tail = "return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}).then(() => self.clients.claim()).then(async () => {\n\t\tconst clients = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });\n\t\tawait Promise.all(clients.map((client) => client.navigate(client.url)));\n\t}));"
	new_activate_tail = "return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}).then(() => self.clients.claim()));"
	if old_navigating_activate_tail in worker:
		worker = worker.replace(old_navigating_activate_tail, new_activate_tail, 1)
	elif old_activate_tail in worker:
		worker = worker.replace(old_activate_tail, new_activate_tail, 1)
	elif "self.clients.claim()" not in worker:
		raise RuntimeError("Could not enable existing-window reload on service-worker update")
	worker = worker.replace(
		"self.skipWaiting().then(() => self.clients.claim()).then(() => self.clients.matchAll()).then((all) => all.forEach((c) => c.navigate(c.url)));",
		"self.skipWaiting().then(() => self.clients.claim());",
		1,
	)
	worker_path.write_text(worker, encoding="utf-8", newline="\n")
	print(f"Prepared {versioned_pack} and an update-aware service worker")


if __name__ == "__main__":
	main()
