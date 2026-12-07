@extern(embed)

package loki

// cSpell:ignore tsdb

import "github.com/joker9944/k8s-config/schema"

bundle: schema.#Bundle & {
	namespace: "loki"
	needs: ["object-storage"]
	wait:        true
	middlewares: false
	secrets: [{
		name: "loki-s3"
		stringData: {
			AWS_ACCESS_KEY_ID: {item: "garage-loki", field: "access key id"}
			AWS_SECRET_ACCESS_KEY: {item: "garage-loki", field: "credential"}
		}
	}]
	repositories: [_grafana]
	before: [_dashboards.out, _rules.out]
	releases: [_loki]
}

_fleetRules: _ @embed(file="files/rules.yaml", type=text)

// Fleet-wide, for the same reason as the dashboards below.
_rules: schema.#ConfigMapFiles & {
	name: "loki-rules"
	ns:   bundle.namespace
	labels: loki_rule:   "1"
	files: "fleet.yaml": _fleetRules
}

// Plaintext dashboard, read from disk at evaluation time. @embed cannot escape
// the package directory, which is why this file lives here.
_logs: _ @embed(file="files/logs.json", type=text)

// Fleet-wide, so it belongs to the store the panels read rather than to any one
// app. Grafana's sidecar searches every namespace, so the label is what places
// it, not the namespace.
_dashboards: schema.#ConfigMapFiles & {
	name: "loki-dashboards"
	ns:   bundle.namespace
	labels: {
		grafana_dashboard:            "1"
		"app.kubernetes.io/name":     "loki"
		"app.kubernetes.io/instance": "loki"
	}
	files: "logs.json": _logs
}

// The OSS loki chart: grafana.github.io kept the loki name for the
// Enterprise-Logs-only lineage (7.x+), OSS moved here at 6.55.0.
_grafana: schema.#HelmRepo & {name: "grafana-community", url: "https://grafana-community.github.io/helm-charts"}

_loki: schema.#Release & {
	name:      "loki"
	namespace: bundle.namespace
	chart:     "loki"
	// renovate: datasource=helm packageName=loki registryUrl=https://grafana-community.github.io/helm-charts
	version:    "21.6.6"
	sourceName: _grafana.name

	// Loki expands these out of its environment at startup — the chart passes
	// -config.expand-env=true unconditionally — so the credentials stay in the
	// Secret instead of landing in the config the chart generates, which is a
	// ConfigMap. Per component rather than global.extraEnvFrom, which would
	// hand them to the memcached pods as well.
	_s3Env: [{secretRef: name: "loki-s3"}]

	values: {
		"loki": {
			// auth needs a reverse proxy supplying basic auth, which nothing in
			// front of loki does today
			auth_enabled: false

			schemaConfig: configs: [{
				from:         "2024-01-01"
				store:        "tsdb"
				object_store: "s3"
				schema:       "v13"
				index: {prefix: "loki_index_", period: "24h"}
			}]

			pattern_ingester: enabled: true

			limits_config: {
				allow_structured_metadata: true
				volume_enabled:            true
				retention_period:          "168h" // 7 * 24h
				// TODO false so alloy can scrape all the logs
				reject_old_samples: false

				// The default chain reaches `container` seventh, which gives a
				// stream missing `app` a plausible name instead of exposing it.
				discover_service_name: ["app"]
			}

			querier: max_concurrent: 2

			// The local store reads one subdirectory per tenant, and with auth off
			// every stream belongs to `fake` — hence the sidecar's folder below.
			rulerConfig: {
				storage: {type: "local", local: directory: "/rules"}
				alertmanager_url: "http://kube-prometheus-stack-alertmanager.kube-prometheus-stack.svc.cluster.local:9093"
			}

			// the garage buckets, addressed in-cluster
			storage: {
				type: "s3"
				bucketNames: {chunks: "loki-chunk", ruler: "loki-ruler", admin: "loki-admin"}
				s3: {
					accessKeyId:      "${AWS_ACCESS_KEY_ID}"
					secretAccessKey:  "${AWS_SECRET_ACCESS_KEY}"
					endpoint:         "http://garage.garage.svc.cluster.local:3900"
					region:           "nyx"
					signatureVersion: "v4"
					s3ForcePathStyle: true
					insecure:         true
					http_config: {}
				}
			}
		}

		// One ServiceMonitor covers the lot: its selector is the chart's own
		// selectorLabels plus `prometheus.io/service-monitor NotIn [false]`, so
		// read, write, backend, the memcached caches and the canary are all in
		// while the headless and gateway Services carry the opt-out label.
		monitoring: {
			serviceMonitor: enabled: true

			// `rules` is not dashboards-only: LokiRequestLatency reads the recording
			// rule cluster_namespace_job_route:loki_request_duration_seconds:99quantile,
			// so alerts without rules leaves that one alert inert rather than broken.
			rules: enabled:  true
			alerts: enabled: true

			// multiCluster stays off — the recording rules keep their cluster_ names
			// but aggregate by no `cluster` label, which is what the metrics side of
			// the label convention asks for.
			dashboards: {
				enabled: true

				// components this cluster does not run: there is no bloom planner,
				// builder or gateway, and the s3 storage is the legacy client rather
				// than the thanos objstore one.
				"loki-bloom-build": enabled:           false
				"loki-bloom-gateway": enabled:         false
				"loki-thanos-object-storage": enabled: false
			}

			// Neither the chart nor the upstream mixin alerts on the canary at all —
			// it ships the metrics and leaves the thresholds open. Duplicates are read
			// from the metric test, which counts the stream in storage, because
			// duplicate_entries_total counts what the websocket tail delivers twice:
			// every hourly tail reconnect replays the last ~100s. The `expected` floor
			// keeps a young pod's few-line edge error from moving the ratio.
			// LokiWatchdog always fires, so a healthy ruler always sends. A ruler
			// holding no rules exports no notifier series at all, hence the
			// vector(0) — without it the alert goes silent in exactly that case.
			// The error ratio is upstream's PrometheusErrorSendingAlertsToAnyAlertmanager.
			additionalPrometheusRules: "loki-ruler": groups: [{
				name: "loki-ruler"
				rules: [{
					alert: "LokiRulerNotSending"
					expr:  "(sum(rate(loki_prometheus_notifications_sent_total[5m])) or vector(0)) == 0"
					"for": "10m"
					labels: severity: "warning"
					annotations: {
						summary:     "Loki's ruler is not sending alerts."
						description: "No Loki ruler has sent an alert to Alertmanager in 10 minutes, although LokiWatchdog always fires; log-based alerts are not reaching anyone."
					}
				}, {
					alert: "LokiRulerErrorSendingAlerts"
					expr:  "min without (alertmanager) (rate(loki_prometheus_notifications_errors_total{alertmanager!~``}[5m]) / rate(loki_prometheus_notifications_sent_total{alertmanager!~``}[5m])) * 100 > 3"
					"for": "15m"
					labels: severity: "critical"
					annotations: {
						summary:     "Loki's ruler is failing to send alerts."
						description: "{{ $labels.pod }} fails to send {{ $value | humanize }}% of its alerts to Alertmanager."
					}
				}]
			}]
			additionalPrometheusRules: "loki-canary": groups: [{
				name: "loki-canary"
				rules: [{
					alert: "LokiCanaryDuplicateEntries"
					expr:  "loki_canary_metric_test_actual / loki_canary_metric_test_expected > 1.01 and loki_canary_metric_test_expected > 1000"
					"for": "15m"
					labels: severity: "warning"
					annotations: {
						summary:     "Alloy is shipping log lines more than once."
						description: "loki-canary {{ $labels.pod }} finds {{ $value | humanizePercentage }} of the lines it wrote stored in Loki; Alloy is shipping log lines more than once."
					}
				}, {
					alert: "LokiCanaryMissingEntries"
					expr:  "sum(increase(loki_canary_missing_entries_total[10m])) > 0"
					"for": "15m"
					labels: severity: "warning"
					annotations: {
						summary:     "Log lines written to stdout are not reaching Loki."
						description: "loki-canary wrote lines to stdout that never came back from Loki; the Alloy → Loki path is losing lines."
					}
				}]
			}]
		}

		// Writing to stdout rather than pushing straight at the gateway is what
		// puts alloy inside the loop the canary measures, so the collection path
		// is covered and not just write and query. It reads its lines back with
		// `{stream="stdout", pod=…}`, which is why alloy reads this one workload
		// from its CRI files and keeps `pod` indexed for it.
		lokiCanary: {
			push: false
			// alloy covers every node; a canary that skipped mother would leave
			// that node's collection path untested.
			tolerations: [schema.#Reserved.any]
		}

		chunksCache: resources: {
			requests: {memory: "983Mi", cpu: "500m"}
			limits: memory: "9830Mi"
		}

		deploymentMode: "SimpleScalable"

		// Loki replicates above the volume — replication_factor 3 puts every line on
		// three ingesters, and everything durable is in Garage — so a replica
		// underneath would pay for the same bytes twice. max_chunk_age bounds the
		// ingester WAL at roughly two hours of ingest, which is why these sit far
		// below the chart's 10Gi default.
		// The gateway was the single largest log source in the cluster — a third of
		// everything nyx shipped, and all of it 2xx: kube-probes, the canary, and
		// alloy's own pushes. Loki logs its own requests in logfmt with the query,
		// byte counts and cache statistics attached, so the access log only
		// duplicated the successful half of that.
		gateway: {
			// "Enable logging of 2xx and 3xx HTTP requests", and on by default. Off,
			// the chart wraps access_log in `if=$loggable` so only the rest survives.
			verboseLogging: false

			// the access-log-exporter sidecar, default-on since 18.x — pointless
			// with the access log configured quiet
			metrics: enabled: false

			nginxConfig: {
				// A JSON line carrying `level` is classified by loki's own distributor
				// (DefaultAllowedLevelFields), so this needs no alloy pipeline at all.
				//
				// The name has to stay `main`: the chart hardcodes `access_log … main`,
				// so renaming the format stops nginx at startup. escape=json is what
				// keeps a quote in a URI or user agent from breaking the object, and
				// $upstream_status is quoted because it is empty when no upstream was
				// reached — where $status and $request_time are always present.
				logFormat: #"""
					main escape=json '{"level":"$log_level","status":$status,"method":"$request_method",'
					  '"path":"$uri","query":"$args","duration":$request_time,'
					  '"upstream_status":"$upstream_status","remote_addr":"$remote_addr",'
					  '"user_agent":"$http_user_agent"}';
					"""#

				// Injected into the http block, which is where a map has to live. It is
				// read by a log_format parsed earlier in the file; nginx resolves
				// variable names after the whole config is loaded, so the forward
				// reference holds. 4xx/5xx split the way gotify splits its own.
				httpSnippet: #"""
					map $status $log_level {
					  ~^5  error;
					  ~^4  warn;
					  default info;
					}
					"""#
			}
		}

		// Rules live with the app they watch, as dashboards and alloy pipelines do.
		// The chart's ClusterRole already grants the cluster-wide read; ConfigMaps
		// only, so the sidecar does not watch every Secret on the cluster.
		sidecar: enableUniqueFilenames: true
		sidecar: rules: {
			folder:          "/rules/fake"
			searchNamespace: "ALL"
			resource:        "configmap"
		}

		backend: {
			replicas:     3
			extraEnvFrom: _s3Env
			persistence: {storageClass: "longhorn-local-strict", size: "2Gi"}
		}
		read: {replicas: 3, extraEnvFrom: _s3Env}
		write: {
			replicas:     3
			extraEnvFrom: _s3Env
			persistence: {storageClass: "longhorn-local-strict", size: "4Gi"}
		}
	}
}
