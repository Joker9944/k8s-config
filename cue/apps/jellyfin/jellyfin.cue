@extern(embed)

package jellyfin

import "github.com/joker9944/k8s-config/schema"

bundle: schema.#Bundle & {
	namespace: "jellyfin"
	// baseline forbids hostPath volumes, and the media mount is one
	needs: ["kanidm"]
	namespaceLabels: {
		"pod-security.kubernetes.io/enforce": "privileged"
		schema.#KanidmProvisioningLabel
	}
	before: [_logs.out]
	releases: [_jellyfin]
	after: [_kanidmAdmins.out, _kanidmUsers.out, _kanidmClient.out]
}

_jellyfinLogs: _ @embed(file="files/jellyfin.alloy", type=text)

// jellyfin's log pipeline, shipped with the app rather than with alloy.
_logs: schema.#AlloyPipeline & {
	app:    "jellyfin"
	ns:     bundle.namespace
	config: _jellyfinLogs
}

_jellyfin: schema.#AppRelease & {
	name:      "jellyfin"
	namespace: bundle.namespace

	let uid = 6003
	let gid = 6000
	let portHTTP = 8096
	host: "jellyfin.vonarx.online"

	let configSize = "10Gi"

	let probe = {
		custom:  true
		enabled: true
		spec: httpGet: {path: "/health", port: portHTTP}
	}

	_backup: schema.#VolsyncRestic & {
		app:           name, vol:  "config", size: configSize
		"uid":         uid, "gid": gid
		cacheCapacity: "4Gi"
	}
	backups: [_backup]

	values: {
		defaultPodOptions: labels: _logs.podLabels

		controllers: jellyfin: {
			type:        "statefulset"
			annotations: _kanidmClient.reloadAnnotations
			pod: {
				runtimeClassName: "nvidia-cdi"
				securityContext: {
					runAsUser:    uid
					runAsGroup:   gid
					runAsNonRoot: true
					fsGroup:      gid
					supplementalGroups: [44, 107, 568]
					seccompProfile: type: "RuntimeDefault"
				}
				tolerations: [
					{key: "nvidia.com/gpu", operator: "Exists", effect: "NoSchedule"},
					schema.#Reserved.storage,
				]
				affinity: nodeAffinity: requiredDuringSchedulingIgnoredDuringExecution: nodeSelectorTerms: [{
					matchExpressions: [{key: "vonarx.online/nfs-host", operator: "Exists"}]
				}]
			}
			// The SSO plugin reads its client secret from its own config, not the
			// environment, so it is written there before each start.
			initContainers: "sso-secret": schema.#Hardened & {
				image: schema.#BaseImage
				args: ["-c", """
					f=/config/plugins/configurations/SSO-Auth.xml
					[ -f "$f" ] || exit 0
					grep -q '<OidSecret>' "$f" || { echo "no <OidSecret> in $f" >&2; exit 1; }
					sed -i "s|<OidSecret>[^<]*</OidSecret>|<OidSecret>$CLIENT_SECRET</OidSecret>|" "$f"
					"""]
				env: CLIENT_SECRET: valueFrom: secretKeyRef: {name: _kanidmClient.secretName, key: "CLIENT_SECRET"}
			}
			containers: jellyfin: schema.#Hardened & {
				image: {
					repository: "ghcr.io/jellyfin/jellyfin"
					tag:        "12.4@sha256:fea863d0cd9ec445985d9c75fc6ed64e38a1d2766cf0c250a33d553f4fc1b771"
				}
				env: {
					UMASK:                       "0002"
					JELLYFIN_PublishedServerUrl: "https://\(host)"
				}
				probes: {
					liveness: probe & {spec: failureThreshold: 6}
					readiness: probe
					startup: probe & {spec: {failureThreshold: 30, periodSeconds: 5}}
				}
				resources: {
					requests: {cpu: "10m", memory: "1Gi"}
					limits: {memory: "8Gi", "nvidia.com/gpu": 1}
				}
			}
		}

		service: jellyfin: {
			controller: "jellyfin"
			primary:    true
			ports: http: {primary: true, port: portHTTP}
		}

		// annotations (incl. the namespace-qualified middleware) come from #Release
		ingress: jellyfin: {
			hosts: [{"host": host, paths: [{path: "/", service: {identifier: "jellyfin", port: "http"}}]}]
			tls: [{hosts: [host], secretName: "wildcard-vonarx-online-cert"}]
		}

		persistence: {
			config: {
				type:       "persistentVolumeClaim"
				accessMode: "ReadWriteOnce"
				retain:     true
				size:       configSize
				dataSourceRef: {apiGroup: "volsync.backube", kind: "ReplicationDestination", "name": "\(name)-dest-config"}
				globalMounts: [{path: "/config"}]
			}
			// outside /config: under it, an emptyDir that failed to mount would put
			// transcodes on the config volume. The cap is a backstop for the node
			// filesystem — kubelet enforces it by evicting the pod, so what actually
			// bounds the directory is jellyfin's own segment deletion.
			transcodes: {type: "emptyDir", sizeLimit: "50Gi", globalMounts: [{path: "/transcodes"}]}
			cache: {type: "emptyDir", globalMounts: [{path: "/cache"}]}
			media: schema.#MediaDataHost & {
				globalMounts: [{path: "/mnt/media-data"}]
			}
			tmp: type: "emptyDir"
		}
	}
}

// ---------------------------------------------------------------------- kanidm

_kanidmAdmins: schema.#KanidmGroup & {name: "jellyfin_admins", member: "media_admins", ns: bundle.namespace}
_kanidmUsers: schema.#KanidmGroup & {name: "jellyfin_users", member: "media_users", ns: bundle.namespace}
_kanidmClient: schema.#KanidmOAuth2Client & {
	name:        "jellyfin"
	ns:          bundle.namespace
	displayname: "Jellyfin"
	origin:      "https://\(_jellyfin.host)/"
	redirectUrl: [
		"https://\(_jellyfin.host)/sso/OID/redirect/kanidm",
		"https://\(_jellyfin.host)/sso/OID/r/kanidm",
	]
	groups: [_kanidmAdmins, _kanidmUsers]
	scopes: ["openid", "profile", "groups"]
}
