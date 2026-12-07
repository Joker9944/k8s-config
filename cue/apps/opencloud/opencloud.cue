package opencloud

// cSpell:ignore decomposedfs decomposeds

import (
	"encoding/yaml"
	"strings"

	"github.com/joker9944/k8s-config/schema"
)

bundle: schema.#Bundle & {
	namespace: "opencloud"
	needs: ["monitoring", "kanidm"]
	namespaceLabels: {
		// kanidm's LDAPS certificate chains to the private CA; trust-manager writes
		// the bundle here for the volume the postRenderer mounts.
		"vonarx.online/distribute-nyx-ca-cert-bundle": "true"
		schema.#KanidmProvisioningLabel
	}
	secrets: [
		{
			name: "opencloud-collabora-credentials"
			stringData: {
				username: {item: "opencloud-collabora", field: "username"}
				password: {item: "opencloud-collabora", field: "password"}
			}
		},
		{
			name: "opencloud-s3"
			stringData: {
				accessKey: {item: "garage-opencloud", field: "access key id"}
				secretKey: {item: "garage-opencloud", field: "credential"}
			}
		},
		{
			name: "opencloud-admin"
			stringData: adminPassword: {item: "opencloud-admin", field: "password"}
		},
		{
			name: "opencloud-init"
			stringData: {
				// Identifiers, not credentials. storageUsersMountID is what every stored
				// file reference resolves against, so none of these may ever change.
				adminUserID:         "b838e2f1-a2b7-447a-b269-dec3c77cf76f"
				systemUserID:        "1b6adadf-22a7-49eb-bfbd-89bd1fcd504b"
				serviceAccountID:    "f1340166-0783-4ea5-af7b-19314bd36969"
				graphApplicationID:  "e734df79-8729-49f6-b487-a429992eafdb"
				storageUsersMountID: "dec42b54-1f84-499f-8e4c-33c0eca858b1"

				idmServicePassword: {item: "opencloud-internal", field: "idm service password"}
				idmRevaServicePassword: {item: "opencloud-internal", field: "idm reva service password"}
				idmIdpServicePassword: {item: "opencloud-internal", field: "idm idp service password"}
				jwtSecret: {item: "opencloud-internal", field: "jwt secret"}
				machineAuthApiKey: {item: "opencloud-internal", field: "machine auth api key"}
				transferSecret: {item: "opencloud-internal", field: "transfer secret"}
				serviceAccountSecret: {item: "opencloud-internal", field: "service account secret"}
				collaborationWopiSecret: {item: "opencloud-internal", field: "collaboration wopi secret"}
				systemUserApiKey: {item: "opencloud-internal", field: "system user api key"}
				urlSigningSecret: {item: "opencloud-internal", field: "url signing secret"}
				thumbnailsTransferSecret: {item: "opencloud-internal", field: "thumbnails transfer secret"}
			}
		},
	]
	repositories: [_repo]
	before: [_ingress, _collaboraIngress]
	releases: [_opencloud]
	after: [_kanidmAdmins.out, _kanidmUsers.out, _kanidmClient.out, _kanidmServiceAccount]
}

// opencloud-eu/helm was archived in favour of a paid offering; this is the
// community fork that carried on, published as an OCI artifact rather than a
// chart index.
_repo: schema.#HelmRepo & {
	name: "opencloud"
	type: "oci"
	url:  "oci://ghcr.io/tim-herbie/opencloud-helm"
}

let host = "cloud.vonarx.online"
let oidcHost = "idm.vonarx.online"
let collaboraHost = "office.vonarx.online"
let tlsSecret = "wildcard-vonarx-online-cert"
let kanidmBaseDN = "dc=idm,dc=vonarx,dc=online"

// HACK The desktop client does not support webfinger yet so we use that client id
// for all clients.
//
// kanidm mints a per-client issuer URL, and OpenCloud validates every token
// against exactly one issuer, so all four apps have to authenticate as the same
// client. The webfinger service is what overrides the vendor-fixed client_id the
// desktop and mobile apps ship with; the key is read last, so it wins over the
// WEB_OIDC_CLIENT_ID the chart emits.
let clientId = strings.ToLower("OpenCloudDesktop")

// Scopes decode as a list, so these are comma-separated — the space-separated
// form the OpenCloud docs show lands as one element holding the whole string.
// Only the sync clients ask for offline_access.
let webfingerScopes = {
	web:     "openid,profile,email,groups_name,roles"
	desktop: "openid,profile,email,groups_name,roles,offline_access"
	android: desktop
	ios:     desktop
}

// The chart builds its ingress tls secretName as `<global.tls.secretName>-opencloud`
// and `-collabora`, which no single shared wildcard can satisfy. Its ingress is
// switched off and the two objects written here instead, so the fleet keeps one
// certificate. The service names and ports are the chart's.
_ingressFor: {
	name:    string
	svc:     string
	svcPort: int
	fqdn:    string

	out: {
		apiVersion: "networking.k8s.io/v1"
		kind:       "Ingress"
		metadata: {
			"name":      name
			namespace:   bundle.namespace
			annotations: _opencloud.ingressAnnotations
		}
		spec: {
			tls: [{hosts: [fqdn], secretName: tlsSecret}]
			rules: [{
				"host": fqdn
				http: paths: [{
					path:     "/"
					pathType: "Prefix"
					backend: service: {name: svc, port: number: svcPort}
				}]
			}]
		}
	}
}

_ingress: (_ingressFor & {
	name: "opencloud", svc: "opencloud-opencloud", svcPort: 9200, fqdn: host
}).out

_collaboraIngress: (_ingressFor & {
	name: "opencloud-collabora", svc: "opencloud-collabora", svcPort: 9980, fqdn: collaboraHost
}).out

_opencloud: schema.#Release & {
	name:      "opencloud"
	namespace: bundle.namespace
	chart:     "opencloud"
	// renovate: datasource=docker packageName=ghcr.io/tim-herbie/opencloud-helm/opencloud
	version:    "3.2.3"
	sourceName: _repo.name

	"host": host

	values: {
		global: {
			domain: {
				opencloud: host
				oidc:      oidcHost
				collabora: collaboraHost
			}
			tls: enabled: true
		}

		ingress: enabled: false

		oidc: {
			issuerUrl:  "https://\(oidcHost)/oauth2/openid/\(clientId)"
			"clientId": clientId
			accountUrl: "https://\(oidcHost)/ui/profile"
		}

		collabora: {
			enabled:        true
			existingSecret: "opencloud-collabora-credentials"
			resources: {
				requests: {cpu: "100m", memory: "256Mi"}
				limits: memory: "2Gi"
			}
		}

		tika: {
			// The chart floats this on `latest-full`, and Tika 4 parses in a forked
			// child JVM whose heap is sized from the cgroup limit — a tag bump moves
			// the memory profile, so it is pinned like every other image here.
			image: {
				repository: "apache/tika"
				tag:        "4.2.0-full@sha256:12a6b0332f1c047dc80489f336ca39fb2332e1810e75cc84e7b07a9b502c1cb0"
			}

			// That child takes MaxRAMPercentage=60 of the limit and shares the cgroup
			// with the ~300Mi parent, so the ceiling covers two JVMs plus their
			// non-heap. At 1500Mi a large PDF OOMKilled the container mid-parse.
			resources: {
				requests: {cpu: "100m", memory: "512Mi"}
				limits: memory: "3Gi"
			}
		}

		monitoring: enabled: true

		opencloud: {
			// every certificate on the path is real
			insecure:       false
			existingSecret: "opencloud-admin"

			// The chart otherwise generates these with `lookup` + randAlphaNum,
			// which re-rolls whenever the lookup comes back empty. storageUsersMountID
			// in particular is what every stored file reference is resolved against.
			initSecrets: existingSecret: "opencloud-init"

			// Excluding "idp" is the chart's switch for external user management:
			// only then does it render the LDAP env block. "idm" is the built-in
			// LDAP server that kanidm replaces; the chart's gate keys on "idp" alone.
			excludeServices: ["idp", "idm"]

			// User state lives only in kanidm, read over LDAPS. The server is
			// read-only — dn=token binds with an api token — hence no
			// autoprovisioning, write-backs, referential integrity or disable
			// attribute.
			proxyAutoprovisionAccounts: false
			ldapServerWriteEnabled:     false
			graphLdapRefintEnabled:     false
			ldap: {
				uri:       "ldaps://kanidm.kanidm-system.svc.cluster.local:3636"
				insecure:  false
				bindDN:    "dn=token"
				secretRef: ldapTokenSecret
				user: {baseDN: kanidmBaseDN, schema: id: "uuid"}
				group: {baseDN: kanidmBaseDN, createBaseDN: kanidmBaseDN, schema: id: "uuid"}
				disableUserMechanism: "none"
			}

			// WEB_OIDC_SCOPE, read by the web service itself, so space-separated.
			// kanidm has no groups_names: the claim is gated on groups_name.
			oidc: scope: "openid profile email groups_name roles"

			env: [
				// The kubelet kills at 30s and storage-users defaults its flush window
				// to the same 30, which races. The chart exposes no
				// terminationGracePeriodSeconds, so give the flush the slack instead.
				{name: "STORAGE_USERS_GRACEFUL_SHUTDOWN_TIMEOUT", value: "20"},

				// The chart's LDAP block fixes the objectclasses at OpenCloud's
				// OpenLDAP defaults; kanidm presents person and group.
				{name: "OC_LDAP_USER_OBJECTCLASS", value: "person"},
				{name: "OC_LDAP_GROUP_OBJECTCLASS", value: "group"},
				// Mounted by the postRenderer below.
				{name: "OC_LDAP_CACERT", value: "/etc/opencloud/ldap-ca/ca.crt"},

				for platform, scopes in webfingerScopes
				for e in [
					{name: "WEBFINGER_\(strings.ToUpper(platform))_OIDC_CLIENT_ID", value: clientId},
					{name: "WEBFINGER_\(strings.ToUpper(platform))_OIDC_CLIENT_SCOPES", value: scopes},
				] {e},
			]

			storage: {
				mode:         "s3" // the chart maps this to the decomposeds3 driver
				systemDriver: "decomposed"
				s3: {
					enabled: true
					external: {
						endpoint:       "http://garage.garage.svc.cluster.local:3900"
						region:         "nyx"
						existingSecret: "opencloud-s3"
						bucket:         "opencloud"
					}
				}
			}

			// decomposeds3 keeps the blobs in garage; this volume holds the
			// decomposedfs metadata and the search index. It is also the tus staging
			// area, which takes a whole upload before the blob moves to garage, so it
			// has to fit the largest single upload — a short volume fails the session
			// with "insufficient storage" and leaks the staged file.
			// TODO volsync — a PVC cannot gain a dataSourceRef after creation, so
			// adding backups means recreating this volume.
			persistence: data: {size: "20Gi", storageClass: "longhorn"}

			// bleve's analysis workers allocate in multi-GB bursts while indexing,
			// and the search backlog only drains if the process survives the burst —
			// an OOMKill mid-drain leaves the queue intact and the next start repeats
			// it. The ceiling covers the burst rather than the steady state, which is
			// ~400Mi.
			resources: {
				requests: {cpu: "128m", memory: "512Mi"}
				limits: memory: "8Gi"
			}
		}
	}

	// The chart has no extra-volume knob, so the CA for the LDAPS hop is
	// patched in after rendering. Its LDAP bind keys are fixed, while kaniop's
	// token Secret carries a single `token` key.
	//
	// The chart hardcodes collabora's probes on /hosting/discovery (~47KB). The
	// kubelet reads only 10KiB of a probe body and hangs up, which collabora logs
	// as an ECONNRESET/EPIPE pair; `/` is its health endpoint and returns "OK".
	postRenderers: [{kustomize: patches: [{patch: yaml.Marshal({
		apiVersion: "apps/v1"
		kind:       "Deployment"
		metadata: name: "opencloud-opencloud"
		spec: template: {
			spec: {
				containers: [{
					name: "opencloud"
					volumeMounts: [{name: "ldap-ca", mountPath: "/etc/opencloud/ldap-ca", readOnly: true}]
					env: [for svc in ["USERS", "GROUPS", "AUTH_BASIC", "IDP", "GRAPH"] {
						name: "\(svc)_LDAP_BIND_PASSWORD"
						valueFrom: secretKeyRef: {name: ldapTokenSecret, key: "token"}
					}]
				}]
				volumes: [{name: "ldap-ca", secret: secretName: "nyx-ca-cert-bundle"}]
			}}
	})
	}, {patch: yaml.Marshal({
		apiVersion: "apps/v1"
		kind:       "Deployment"
		metadata: name: "opencloud-collabora"
		spec: template: spec: containers: [{
			name: "collabora"
			livenessProbe: httpGet: path:  "/"
			readinessProbe: httpGet: path: "/"
		}]
	})
	}]}]
}

// ---------------------------------------------------------------------- kanidm

_kanidmAdmins: schema.#KanidmGroup & {name: "opencloud_admins", member: "cloud_admins", ns: bundle.namespace}
_kanidmUsers: schema.#KanidmGroup & {name: "opencloud_users", member: "cloud_users", ns: bundle.namespace}

// Public on PKCE: the chart carries no client-secret setting. Mobile redirects
// are opaque origins, matched on scheme and authority; the desktop app listens
// on an ephemeral localhost port.
_kanidmClient: schema.#KanidmOAuth2Client & {
	name:        clientId
	ns:          bundle.namespace
	displayname: "OpenCloud"
	origin:      "https://\(host)/"
	redirectUrl: [
		origin,
		"https://\(host)/oidc-callback.html",
		"https://\(host)/oidc-silent-redirect.html",
		"oc://android.opencloud.eu",
		"oc://ios.opencloud.eu",
	]
	groups: [_kanidmAdmins, _kanidmUsers]
	// `roles` has to be granted as a scope as well as mapped as a claim. Only the
	// sync clients spend offline_access.
	scopes: ["openid", "profile", "email", "groups_name", "roles", "offline_access"]
	spec: {
		public:                 true
		allowLocalhostRedirect: true
		// PROXY_ROLE_ASSIGNMENT_OIDC_CLAIM is `roles`; the values are the proxy's
		// own role names.
		claimMap: [{
			name:         "roles"
			joinStrategy: "array"
			valuesMap: [
				{group: _kanidmAdmins.name, values: ["opencloudAdmin"]},
				{group: _kanidmUsers.name, values: ["opencloudUser"]},
			]
		}]
	}
}

let ldapTokenSecret = "opencloud-ldap-token"

// The LDAPS bind identity. Only the entry manager can issue tokens, and kaniop
// authenticates as idm_admin. Its membership in the builtin
// idm_account_mail_read is set by hand.
_kanidmServiceAccount: {
	apiVersion: "kaniop.rs/v1beta1"
	kind:       "KanidmServiceAccount"
	metadata: {name: "opencloud", namespace: bundle.namespace}
	spec: {
		kanidmRef: schema.#KanidmRef
		serviceAccountAttributes: {
			displayname:    "OpenCloud LDAP Service"
			entryManagedBy: "idm_admin"
		}
		apiTokens: [{label: "opencloud-ldap", purpose: "readonly", secretName: ldapTokenSecret}]
	}
}
