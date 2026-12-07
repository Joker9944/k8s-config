package manifests

// Renders the fleet into a directory Flux can reconcile:
//
//   <out>/
//     sync/nyx-manifests-sync.yaml  the level-3 Kustomizations
//     <bundle>/manifests.yaml       everything the bundle declares
//
// Run it from cue/ with `cue cmd --inject out=<dir> render ./manifests`. Every
// task is produced by a comprehension over the bundles, so adding a workload
// adds its files with nothing here to edit.

import (
	"encoding/yaml"
	"tool/file"
)

_out: string @tag(out)

command: render: {
	// The sync directory sits beside the bundles rather than above them, because
	// kustomize-controller's generated kustomization walks subdirectories: with
	// the sync file at the artifact root, the level-2 Kustomization would apply
	// every bundle a second time.
	"mkdir-sync": file.Mkdir & {
		path:          "\(_out)/sync"
		createParents: true
	}

	"sync": file.Create & {
		$after:   command.render["mkdir-sync"]
		filename: "\(_out)/sync/\(manifests.name)-sync.yaml"
		contents: yaml.MarshalStream(manifests.sync)
	}

	for name, _ in manifests.bundles {
		"mkdir-\(name)": file.Mkdir & {
			path:          "\(_out)/\(name)"
			createParents: true
		}
	}

	for name, doc in manifests.rendered {
		"manifests-\(name)": file.Create & {
			$after:   command.render["mkdir-\(name)"]
			filename: "\(_out)/\(name)/manifests.yaml"
			contents: doc
		}
	}
}
