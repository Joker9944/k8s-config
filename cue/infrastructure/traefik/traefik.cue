@extern(embed)

package traefik

// cSpell:ignore kubernetescrd lukaszraczylo traefikoidc

import "github.com/joker9944/k8s-config/schema"

bundle: schema.#Bundle & {
	namespace: "traefik-system"
	wait:      true
	needs: ["ingress-certificate", "redis", "monitoring"]
	secrets: [{
		name: "traefik-oidc-redis"
		// the oidc middleware in servarr reads it from its own namespace
		annotations: {
			"reflector.v1.k8s.emberstack.com/reflection-allowed":         "true"
			"reflector.v1.k8s.emberstack.com/reflection-auto-enabled":    "true"
			"reflector.v1.k8s.emberstack.com/reflection-auto-namespaces": "servarr"
		}
		stringData: password: {item: "traefik-oidc-redis", field: "password"}
	}]

	// The ingress controller's own namespace serves nothing, so it installs no
	// middlewares; every other namespace gets its own set.
	middlewares: false

	repositories: [
		_traefikRepo,
		schema.#HelmRepo & {name: "ot-helm", url: "https://ot-container-kit.github.io/helm-charts", interval: "30m"},
	]
	before: [_dashboards.out]
	releases: [_traefik, _oidcRedis]
}

// Plaintext dashboard, read from disk at evaluation time. @embed cannot escape
// the package directory, which is why this file lives here.
_traefikDashboard: _ @embed(file="files/traefik.json", type=text)

// Upstream's contrib dashboard, vendored and patched: the `service` label it
// queries is `backend` here, and its export-format datasource input is an
// ordinary variable. Its SLO and Apdex panels read the `0.3` and `1.2` bucket
// boundaries directly rather than interpolating a quantile, so those two
// buckets cannot be dropped from `metrics.prometheus.buckets`.
_dashboards: schema.#ConfigMapFiles & {
	name: "traefik-dashboards"
	ns:   bundle.namespace
	labels: {
		grafana_dashboard:            "1"
		"app.kubernetes.io/name":     "traefik"
		"app.kubernetes.io/instance": "traefik"
	}
	files: "traefik.json": _traefikDashboard
}

_traefikRepo: schema.#HelmRepo & {
	name:     "traefik"
	url:      "https://traefik.github.io/charts"
	interval: "30m"
}

_traefik: schema.#Release & {
	name:      "traefik"
	namespace: bundle.namespace
	chart:     "traefik"
	// renovate: datasource=helm packageName=traefik registryUrl=https://traefik.github.io/charts
	version:    "43.4.0"
	sourceName: _traefikRepo.name
	crds:       true

	values: {
		// a DaemonSet so externalTrafficPolicy: Local routes node-locally, on the
		// WireGuard spokes only — a packet reaching a node with no tunnel and no
		// pod is dropped rather than forwarded
		deployment: kind: "DaemonSet"

		nodeSelector: "\(schema.#IngressSpoke)": "true"

		ingressClass: enabled: false

		// Generated CRD names join namespace and name with an underscore, which
		// every `@kubernetescrd` reference in the fleet spells out. The chart only
		// ever emits this flag when true, so returning to the legacy `-` scheme
		// needs a raw additionalArguments entry, not `safeNaming: false`.
		providers: kubernetesCRD: safeNaming: true

		// Backends that derive variable names from header names (WSGI, CGI)
		// read `X_Auth_User` as `X-Auth-User`, so a client can spoof
		// what Traefik manages.
		ports: {
			// the edge's nginx answers :80 itself, so nothing reaches this one
			web: {
				http: aliasHeadersStrategy: "delete"
				expose: default:            false
			}
			websecure: {
				http: aliasHeadersStrategy: "delete"

				// the tunnel's own port, fixed because the edge's nginx upstream
				// and the spokes' firewall rule both name it
				exposedPort: 8443
				nodePort:    schema.#EdgeNodePort

				// Only the hub may speak PROXY protocol. Get this wrong and every
				// request carries the hub's address instead of the client's, so
				// basic-ratelimit shares one bucket across the whole internet.
				proxyProtocol: trustedIPs: [schema.#WireGuardHubIP]
				forwardedHeaders: trustedIPs: [schema.#WireGuardHubIP]
			}
			traefik: http: aliasHeadersStrategy: "delete"
			metrics: http: aliasHeadersStrategy: "delete"
		}

		metrics: prometheus: {
			service: enabled: true
			serviceMonitor: {
				enabled: true

				// Traefik labels its backends `service`, which is also the target
				// label carrying the Service object's name, so the scrape renames the
				// exposed one to `exported_service`. honorLabels would resolve the
				// collision the other way and cost the target label the convention
				// wants, so the exposed one is given a name of its own instead.
				metricRelabelings: [
					{sourceLabels: ["exported_service"], targetLabel: "backend"},
					{action: "labeldrop", regex: "exported_service"},
				]
			}
		}

		// oidc backs the forward-auth middleware
		experimental: plugins: {
			oidc: {
				moduleName: "github.com/lukaszraczylo/traefikoidc"
				// renovate: datasource=github-tags depName=oidc-traefik-plugin packageName=lukaszraczylo/traefikoidc versioning=semver-coerced
				version: "v1.0.128"
			}
		}

		log: {level: "INFO", format: "json"}
		accessLog: {
			enabled: true
			format:  "json"
			// The log reaches Loki, which every Grafana user can query. The names
			// govern the request, origin and downstream copies of each header alike.
			fields: headers: {
				defaultMode: "keep"
				names: {
					Authorization:         "redact"
					"Proxy-Authorization": "redact"
					Cookie:                "redact"
					"Set-Cookie":          "redact"
				}
			}
		}

		service: spec: {
			type:                  "NodePort"
			externalTrafficPolicy: "Local"
		}
	}
}

// Session store for the oidc plugin.
_oidcRedis: schema.#Release & {
	name:      "traefik-oidc-redis"
	namespace: bundle.namespace
	chart:     "redis-replication"
	// renovate: datasource=helm packageName=redis-replication registryUrl=https://ot-container-kit.github.io/helm-charts
	version:    "0.17.3"
	sourceName: "ot-helm"

	values: redisReplication: redisSecret: {
		secretName: name
		secretKey:  "password"
	}
}
