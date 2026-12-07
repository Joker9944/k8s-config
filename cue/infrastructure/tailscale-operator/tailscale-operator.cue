package tailscaleoperator //cSpell:ignore tailscaleoperator

import "github.com/joker9944/k8s-config/schema"

bundle: schema.#Bundle & {
	namespace: "tailscale"
	secrets: [{
		name: "tailscale-operator-oauth"
		stringData: {
			client_id: {item: "tailscale-operator", field: "username"}
			client_secret: {item: "tailscale-operator", field: "credential"}
		}
	}]
	wait:        true
	middlewares: false
	repositories: [
		schema.#HelmRepo & {name: "tailscale", url: "https://pkgs.tailscale.com/helmcharts", interval: "30m"},
	]
	releases: [_tailscaleOperator]
}

_tailscaleOperator: schema.#Release & {
	name:      "tailscale-operator"
	namespace: bundle.namespace
	chart:     "tailscale-operator"
	// renovate: datasource=helm packageName=tailscale-operator registryUrl=https://pkgs.tailscale.com/helmcharts
	version:    "1.106.4"
	sourceName: "tailscale"
	interval:   "5m"
	values: {
		fullnameOverride: "tailscale-operator"
		operatorConfig: defaultTags: ["tag:nyx-operator"]
		proxyConfig: defaultTags: "tag:nyx-internal"
	}
}
