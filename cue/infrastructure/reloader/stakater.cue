package reloader

// cSpell:ignore stakater

import "github.com/joker9944/k8s-config/schema"

bundle: schema.#Bundle & {
	namespace:   "reloader-system"
	middlewares: false
	repositories: [
		schema.#HelmRepo & {name: "stakater", url: "https://stakater.github.io/stakater-charts"},
	]
	releases: [_reloader]
}

// Rolls a workload when a Secret it names in a reload annotation changes;
// the consumers of kanidm's OAuth2 client Secrets use it.
_reloader: schema.#Release & {
	name:      "reloader"
	namespace: bundle.namespace
	chart:     "reloader"
	// renovate: datasource=helm packageName=reloader registryUrl=https://stakater.github.io/stakater-charts
	version:    "2.2.21"
	sourceName: "stakater"
	hasValues:  false
}
