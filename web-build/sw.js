// Replace the earlier Wayward cache and make installed copies load the current build.
self.addEventListener("install", (event) => {
	event.waitUntil(self.skipWaiting());
});

self.addEventListener("activate", (event) => {
	event.waitUntil((async () => {
		const cacheNames = await caches.keys();
		await Promise.all(cacheNames
			.filter((name) => name === "wayward-v4" || name.startsWith("Wayward-sw-cache-"))
			.map((name) => caches.delete(name)));
		await self.clients.claim();
		const clients = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
		await Promise.all(clients
			.filter((client) => new URL(client.url).origin === self.location.origin)
			.map((client) => client.navigate(client.url)));
	})());
});
