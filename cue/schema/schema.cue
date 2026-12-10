package schema

import "strings"

// ---------------------------------------------------------------- constraints
// House style, enforced by the type checker rather than by review.

// Images must be pinned by tag AND digest.
#Digest: =~"^[^@]+@sha256:[0-9a-f]{64}$"

// Every container in the fleet is hardened. Not overridable per-app: an
// exception has to be spelled with a different definition, so `grep` finds it.
#Hardened: #HardenedBase & {
	securityContext: readOnlyRootFilesystem: true
}

// The sanctioned exception, for images that will not run on a read-only root.
// Using this is a policy decision and should stay rare.
#HardenedWritableRoot: #HardenedBase & {
	securityContext: readOnlyRootFilesystem: false
}

// The sanctioned exception for a container that has to run privileged.
// Kubernetes rejects `privileged: true` together with
// `allowPrivilegeEscalation: false`, so this one drops the field rather than the
// constraint; the capability drop and the read-only root still hold.
// generic-device-plugin is the only user, and it is privileged because it hands
// out host devices.
#HardenedPrivileged: #PinnedImage & {
	securityContext: {
		privileged:             true
		readOnlyRootFilesystem: true
		capabilities: {drop: ["ALL"], ...}
		...
	}
}

#HardenedBase: #PinnedImage & {
	securityContext: {
		allowPrivilegeEscalation: false
		// open: a container may add back a capability it genuinely needs
		capabilities: {drop: ["ALL"], ...}
		...
	}
}

// images/base.nix, for containers that only run a script.
#BaseImage: {
	repository: "ghcr.io/joker9944/base"
	tag:        "1.1.0@sha256:43992cac9b40dd3384a85175fe219421a53cd31bbe2d07c2891a445cd24562f9"
}

#PinnedImage: {
	image: {
		repository: string
		tag:        #Digest
	}
	...
}

// ------------------------------------------------------------------ middleware
// Replaces components/common-middlewares. The namespace is a parameter, so the
// PLACEHOLDER/replacements machinery disappears.

#Middlewares: {
	ns: string
	_m: {apiVersion: "traefik.io/v1alpha1", kind: "Middleware"}
	_basics: [{name: "basic-ratelimit"}, {name: "basic-secure-headers"}, {name: "compress"}]

	out: [
		{_m, metadata: {name: "basic-ratelimit", namespace: ns}, spec: rateLimit: {average: 600, burst: 400}},
		{_m, metadata: {name: "basic-secure-headers", namespace: ns}, spec: headers: {
			accessControlAllowMethods: ["GET", "OPTIONS", "HEAD", "PUT"]
			accessControlMaxAge: 100
			browserXssFilter:    true
			contentTypeNosniff:  true
			customRequestHeaders: "X-Forwarded-Proto": "https"
			customResponseHeaders: server:             ""
			forceSTSHeader: true
			referrerPolicy: "same-origin"
			stsSeconds:     63072000
		}},
		{_m, metadata: {name: "chain-basic", namespace: ns}, spec: chain: middlewares: _basics},
		{_m, metadata: {name: "compress", namespace: ns}, spec: compress: {}},
	]
}

// ---------------------------------------------------------------------- tailnet
// The tailscale operator is a second ingress path, parallel to Traefik rather
// than behind it, so chain-basic does not apply to a tailnet ingress: no rate
// limit, no secure headers. The tailnet is the perimeter.

#TailnetDomain:     "stoat-herring.ts.net"
#TailnetProxyGroup: "ingress-proxies"

// What a chart needs in order to be served by the operator: the class, the
// annotation naming the ProxyGroup, and the host. Only those two fields are
// read — `shouldExpose` wants nothing else, and tags come from the operator's
// own proxyConfig.defaultTags.
//
// The host must be the FQDN, not the bare label the upstream example shows: the
// operator cuts the advertised name at the first dot, but it also drops any
// rule whose host is non-empty and unequal to the full name — which would leave
// the Ingress reconciled, addressed and serving nothing. No Secret is involved
// either way; tailscale provisions and serves the certificate, and
// `spec.tls[].secretName` is never read.
#TailnetIngress: {
	label: string
	host:  "\(label).\(#TailnetDomain)"
	class: "tailscale"
	annotations: "tailscale.com/proxy-group": #TailnetProxyGroup
}

// -------------------------------------------------------------------- secrets
// A Secret's shape and the source of every value, never the value itself.
// secrets-apply resolves and applies them; Flux never sees one. See
// /workflows/secrets.md.

// A field of an item in the 1Password vault #Manifests names. The item title
// becomes the name part of an annotation key, so it has to be a valid one.
#Ref: {
	item:  =~"^[A-Za-z0-9]([A-Za-z0-9._-]{0,61}[A-Za-z0-9])?$"
	field: string
}

// A plain string is a literal.
#Part: string | #Ref

#Secret: {
	name: string
	// #Bundle supplies its own; a #ConfigBundle's Secrets name theirs.
	namespace?: string
	labels: [string]:      string
	annotations: [string]: string

	// A list of parts is joined in order.
	stringData: [string]: #Part | [...#Part]

	// Supplied by #Manifests.
	_vault: string

	// What secrets-apply reads: every value normalized to a list of tagged parts.
	_export: {
		"name":        name
		"namespace":   namespace
		"labels":      labels
		"annotations": annotations
		_parts: {
			for k, v in stringData {
				if (v & [...]) != _|_ {(k): v}
				if (v & [...]) == _|_ {(k): [v]}
			}
		}
		"stringData": {
			for k, ps in _parts {
				(k): [for p in ps {
					if (p & string) != _|_ {lit: p}
					if (p & #Ref) != _|_ {ref: "op://\(_vault)/\(p.item)/\(p.field)"}
				}]
			}
		}
	}
}

// -------------------------------------------------------------------- volsync
// Replaces ~45 lines of copy-pasted rawResources per backed-up volume.

#VolsyncRestic: {
	app: string, vol: string, size: string
	uid: int, gid:    int

	// gotify's data volume is ReadWriteMany; every other backed-up volume is RWO.
	accessMode: string | *"ReadWriteOnce"

	// restic's cache grows with file count, not data size.
	cacheCapacity: string | *"1Gi"

	copyMethod: *"Clone" | "Snapshot"

	// The vault item holding the repository password.
	resticItem: string | *"restic-\(app)"

	// The repository's path in the bucket. Moving it does not move the backups:
	// volsync would start an empty repository at the new path.
	repositoryPath: string | *"\(app)/\(vol)"

	// The Secret `repository` resolves against; #Bundle collects it.
	secretName: "\(app)-restic-\(vol)"

	secret: #Secret & {
		name: secretName
		stringData: {
			AWS_ACCESS_KEY_ID: {item: "s3-backup", field: "access key id"}
			AWS_SECRET_ACCESS_KEY: {item: "s3-backup", field: "credential"}
			RESTIC_PASSWORD: {item: resticItem, field: "password"}
			RESTIC_REPOSITORY: ["s3:", {item: "s3-backup", field: "hostname"}, "/k8s-pvc-backup/\(repositoryPath)"]
		}
	}

	// app-template's claim name; an operator-owned StatefulSet names its own.
	pvc: string | *"\(app)-\(vol)"

	_mover: {runAsUser: uid, runAsGroup: gid, fsGroup: gid}
	_moverLabels: {"app.kubernetes.io/name": "volsync"}

	out: {
		"dest-\(vol)": {
			// BOOTSTRAP: every destination is enabled so a fresh cluster restores
			// rather than starting empty. Revert to `false` once all nine volumes
			// have restored — see /platform/backup-and-restore.md.
			enabled: false
			manifest: {
				apiVersion: "volsync.backube/v1alpha1"
				kind:       "ReplicationDestination"
				spec: {
					trigger: manual: "restore-once"
					restic: {
						repository: secretName
						accessModes: [accessMode]
						capacity:                size
						copyMethod:              "Snapshot"
						moverSecurityContext:    _mover
						moverPodLabels:          _moverLabels
						storageClassName:        "longhorn"
						volumeSnapshotClassName: "longhorn"
					}
				}
			}
		}
		"source-\(vol)": {
			enabled: true
			manifest: {
				apiVersion: "volsync.backube/v1alpha1"
				kind:       "ReplicationSource"
				spec: {
					sourcePVC: pvc
					trigger: schedule: "@daily"
					restic: {
						repository:        secretName
						pruneIntervalDays: 7
						retain: {daily: 7, weekly: 4}
						"copyMethod": copyMethod
						if copyMethod == "Snapshot" {
							volumeSnapshotClassName: "longhorn"
						}
						storageClassName:      "longhorn-local-lax"
						cacheStorageClassName: "longhorn"
						"cacheCapacity":       cacheCapacity
						moverSecurityContext:  _mover
						moverPodLabels:        _moverLabels
					}
				}
			}
		}
	}
}

// ----------------------------------------------------------------- config maps
// Replaces configMapGenerator together with the nameReference `configurations`
// hack each user carries: the name is stable, so nothing has to chase a content
// hash into spec.values.

#ConfigMapFiles: {
	name: string
	ns:   string
	files: [string]: string

	// Grafana's sidecar discovers dashboards by label, so a ConfigMap can need
	// them even though the namespace and name are already fixed.
	labels: [string]: string

	out: {
		apiVersion: "v1"
		kind:       "ConfigMap"
		metadata: {
			"name":    name
			namespace: ns
			if len(labels) > 0 {"labels": labels}
		}
		data: files
	}
}

// --------------------------------------------------------------- log pipelines
// A workload's own Alloy config. Alloy loads /etc/alloy.d as one graph, so a
// file dropped in by the sidecar is live config; see /platform/observability.md.
//
// The two halves have to agree and are therefore produced together: `podLabels`
// goes on the workload's pods and is what its own `discovery.relabel` keeps on,
// while the same name keys the ConfigMap the sidecar delivers. Deriving the key
// from `app` is also what stops two workloads from writing the same filename
// into the shared directory.

#AlloyPipeline: {
	app:    string // also the value of the claim label
	ns:     string
	config: string // the @embed'd .alloy text

	claim: "logs.vonarx.online/pipeline"
	podLabels: (claim): app

	// The base config keeps every pod whose claim label is empty, so carrying
	// one is the whole opt-out: alloy never learns a workload's name.
	_cm: #ConfigMapFiles & {
		name: "\(app)-alloy"
		"ns": ns
		labels: alloy_config:  "1"
		files: "\(app).alloy": config
	}
	out: _cm.out
}

// ------------------------------------------------------------ namespace certs
// Replaces components/namespace-cert together with its kanidm-specific twin,
// which differed only by a hardcoded `namespace:` working around
// kustomize#5953. The namespace is a parameter, so there is nothing to duplicate.

#NamespaceCert: {
	ns: string

	out: {
		apiVersion: "cert-manager.io/v1"
		kind:       "Certificate"
		metadata: {name: "wildcard-\(ns)", namespace: ns}
		spec: {
			dnsNames: ["*.\(ns).svc.cluster.local", "*.\(ns)"]
			issuerRef: {
				group: "cert-manager.io"
				kind:  "ClusterIssuer"
				name:  "nyx-intermediate-ca"
			}
			secretName: "wildcard-\(ns)-cert"
		}
	}
}

// ------------------------------------------------------------------ scheduling
// `mother` carries `vonarx.online/reserved=storage:NoSchedule`, keeping its
// capacity for ZFS and NFS. Infrastructure that has to cover every node tolerates
// the key whatever a node is reserved for; a workload deliberately placed there
// matches the value, so `grep` finds every such placement.

#Reserved: {
	key:    "vonarx.online/reserved"
	value:  "storage"
	effect: "NoSchedule"

	any: {"key": key, operator: "Exists", "effect": effect}
	storage: {"key": key, operator: "Equal", "value": value, "effect": effect}

	// longhorn configures its system-managed components with a taint string
	// rather than a pod-spec toleration
	taint: "\(key)=\(value):\(effect)"
}

// ------------------------------------------------------------------ media data
// The media tree every media workload reads, in one place because the address
// moves with the host. Open, so a workload can add its own mounts.

// no /mnt prefix: the pool has no local mountpoint, and TrueNAS only showed one
// because it imported with altroot=/mnt
_mediaDataPath: "/chronos/media-data"

#MediaData: {
	type:   "nfs"
	server: "192.168.1.24"
	path:   _mediaDataPath
	...
}

// For a workload placed on the NFS host itself, which reads the dataset off the
// local pool instead of looping through nfsd. `Directory` makes kubelet fail the
// pod when the dataset is not mounted, rather than bind an empty path.
#MediaDataHost: {
	type:         "hostPath"
	hostPath:     _mediaDataPath
	hostPathType: "Directory"
	...
}

// ------------------------------------------------------------ cluster networks
// k3s's defaults, which are not kubeadm's — a workload that trusts the reverse
// proxy or firewalls its own egress has to name them, and naming them here is
// what stops the next migration from missing a copy.

#PodCIDR: "10.42.0.0/16"

#ServiceCIDR: "10.43.0.0/16"

// ---------------------------------------------------------------- edge ingress
// The cluster is CGNAT'd, so public traffic arrives over a hub-spoke WireGuard
// tunnel from the edge VPS. nginx there terminates nothing and prefixes each
// connection with a PROXY protocol header; the hub's transit address is what
// Traefik has to trust for the real client IP to survive. Country filtering
// happens on the edge, not here. `#EdgeNodePort` is mirrored by the edge's nginx
// upstream and the spokes' firewall rule in nix-config.

#IngressSpoke: "vonarx.online/ingress-spoke"
#EdgeNodePort: 30443

// UDP the edge's nginx splices to a NodePort directly, bypassing Traefik, keyed
// by the public port on the edge. Mirrored by `udpForwards` in nix-config's
// wgEdge.nix.
#EdgeUDPNodePorts: {
	valheim: {"2456": 32456, "2457": 32457}
}

// The hub's transit address. Traefik's trust lists want it as a /32; a scrape
// target wants the bare address, so the CIDR is derived rather than restated.
#WireGuardHubAddr: "10.100.0.254"

#WireGuardHubIP: "\(#WireGuardHubAddr)/32"

// ----------------------------------------------------------------------- kanidm
// kaniop reconciles group and OAuth2 client CRs only in namespaces carrying
// this label. A CR adopts an existing entry of the same name and deletes the
// entry when it is deleted.

#KanidmProvisioningLabel: "vonarx.online/kanidm-provisioning": "true"
#KanidmRef: {name: "kanidm", namespace: "kanidm-system"}

// An app group whose only member is its tier group. `members` is an exact
// list, so the tier groups — which hold the people — stay out of the repo.
#KanidmGroup: {
	name:   string
	member: string
	ns:     string

	out: {
		apiVersion: "kaniop.rs/v1beta1"
		kind:       "KanidmGroup"
		metadata: {
			"name":    strings.Replace(name, "_", "-", -1)
			namespace: ns
			// Deleting the CR deletes the group. Removing it from git leaves both.
			annotations: "kustomize.toolkit.fluxcd.io/prune": "disabled"
		}
		spec: {
			kanidmRef:  #KanidmRef
			kanidmName: name
			members: [member]
		}
	}
}

// A confidential client authorising by group: every group in `groups` is
// granted the same `scopes`. Anything else the CR takes goes in `spec`.
// kaniop writes the credentials to `secretName` as CLIENT_ID and CLIENT_SECRET;
// a consumer puts `reloadAnnotations` on its workload to roll when they change.
#KanidmOAuth2Client: {
	name:        string
	ns:          string
	displayname: string
	origin:      string
	redirectUrl: [...string]
	groups: [...#KanidmGroup]
	scopes: [...string]
	spec: {...}

	secretName: "\(name)-kanidm-oauth2-credentials"
	issuer:     "https://idm.vonarx.online/oauth2/openid/\(name)"

	reloadAnnotations: "secret.reloader.stakater.com/reload": secretName

	out: {
		apiVersion: "kaniop.rs/v1beta1"
		kind:       "KanidmOAuth2Client"
		metadata: {"name": name, namespace: ns}
		"spec": {
			kanidmRef:           #KanidmRef
			"displayname":       displayname
			"origin":            origin
			"redirectUrl":       redirectUrl
			strictRedirectUrl:   true
			preferShortUsername: *true | bool
			scopeMap: [for g in groups {group: g.name, "scopes": scopes}]
			spec
		}
	}
}
