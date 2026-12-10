@extern(embed)

package komga

// cSpell:ignore ACCOUNTCREATION ALLOWEDORIGINS CLIENTID CLIENTSECRET gotson OIDCEMAILVERIFICATION SPRINGFRAMEWORK

import "github.com/joker9944/k8s-config/schema"

bundle: schema.#Bundle & {
	namespace: "komga"
	needs: ["kanidm"]
	namespaceLabels: schema.#KanidmProvisioningLabel
	before: [_configOverlay.out]
	releases: [_komga]
	after: [_kanidmAdmins.out, _kanidmUsers.out, _kanidmClient.out]
}

// Plaintext config, read from disk at evaluation time. @embed cannot escape the
// package directory, which is why this file lives here.
_applicationYml: _ @embed(file="files/application.yml", type=text)

_configOverlay: schema.#ConfigMapFiles & {
	name: "komga-config-overlay"
	ns:   "komga"
	files: "application.yml": _applicationYml
}

_komga: schema.#AppRelease & {
	name:      "komga"
	namespace: "komga"

	let uid = 6013
	let gid = 6000
	let portHTTP = 25600
	host: "komga.vonarx.online"

	let configSize = "1Gi"

	_backup: schema.#VolsyncRestic & {
		app:        name, vol:  "config", size: configSize
		"uid":      uid, "gid": gid
		copyMethod: "Snapshot"
	}
	backups: [_backup]

	values: {
		controllers: komga: {
			type:        "statefulset"
			annotations: _kanidmClient.reloadAnnotations
			pod: {
				securityContext: {
					runAsUser:           uid
					runAsGroup:          gid
					runAsNonRoot:        true
					fsGroup:             gid
					fsGroupChangePolicy: "OnRootMismatch"
					supplementalGroups: [568]
					seccompProfile: type: "RuntimeDefault"
				}
			}
			// TODO Probes
			// TODO Resources
			containers: komga: schema.#Hardened & {
				image: {
					repository: "gotson/komga"
					tag:        "1.30.2@sha256:e4198a0d529d2be70bee5012484538154897c2d3071043b133bdaeacb806444e"
				}
				env: {
					UMASK:                       "0002"
					SERVER_PORT:                 portHTTP
					KOMGA_CORS_ALLOWEDORIGINS:   "https://\(host)"
					KOMGA_OAUTH2ACCOUNTCREATION: "true"
					KOMGA_OIDCEMAILVERIFICATION: "false"
					SPRING_SECURITY_OAUTH2_CLIENT_REGISTRATION_KANIDM_CLIENTID: valueFrom: secretKeyRef: {name: _kanidmClient.secretName, key: "CLIENT_ID"}
					SPRING_SECURITY_OAUTH2_CLIENT_REGISTRATION_KANIDM_CLIENTSECRET: valueFrom: secretKeyRef: {name: _kanidmClient.secretName, key: "CLIENT_SECRET"}
					LOGGING_LEVEL_ORG_SPRINGFRAMEWORK_SECURITY: "INFO"
				}
			}
		}

		service: komga: {
			controller: "komga"
			ports: http: port: portHTTP
		}

		ingress: komga: {
			hosts: [{"host": host, paths: [{path: "/", service: {identifier: "komga", port: "http"}}]}]
			tls: [{hosts: [host], secretName: "wildcard-vonarx-online-cert"}]
		}

		persistence: {
			config: {
				type:       "persistentVolumeClaim"
				accessMode: "ReadWriteOnce"
				retain:     true
				size:       configSize
				dataSourceRef: {apiGroup: "volsync.backube", kind: "ReplicationDestination", "name": "\(name)-dest-config"}
			}
			"config-overlay": {
				type: "configMap"
				name: _configOverlay.name
				globalMounts: [{path: "/config/application.yml", subPath: "application.yml"}]
			}
			data: schema.#MediaData
			tmp: type: "emptyDir"
		}
	}
}

// ---------------------------------------------------------------------- kanidm

_kanidmAdmins: schema.#KanidmGroup & {name: "komga_admins", member: "media_admins", ns: bundle.namespace}
_kanidmUsers: schema.#KanidmGroup & {name: "komga_users", member: "media_users", ns: bundle.namespace}
_kanidmClient: schema.#KanidmOAuth2Client & {
	name:        "komga"
	ns:          bundle.namespace
	displayname: "Komga"
	origin:      "https://\(_komga.host)/"
	redirectUrl: [
		"https://\(_komga.host)/login/oauth2/code/kanidm",
	]
	groups: [_kanidmAdmins, _kanidmUsers]
	scopes: ["openid", "profile", "email"]
	// Spring Security sends no PKCE for a confidential client and expects RS256
	// ID tokens.
	spec: {
		allowInsecureClientDisablePkce: true
		jwtLegacyCryptoEnable:          true
	}
}
