# shellcheck shell=bash

# Each distinct ref becomes OP_<n>: the name its value arrives under in the
# environment of `op run`. Every item a Secret reads from is annotated with
# when it was last edited in 1Password.
# shellcheck disable=SC2016 # a jq program, single-quoted on purpose
plan_program='
	[.secrets[$todo[]]] as $secrets
	| ([$secrets[].stringData[][] | .ref // empty] | unique) as $refs
	| {
		refs: [$refs | to_entries[] | {var: "OP_\(.key)", ref: .value}],
		secrets: [$secrets[]
			| .annotations += ([.stringData[][] | .ref // empty | split("/")[3]] | unique
				| map({key: "secrets-apply.vonarx.online/\(.)", value: ($updated[.] // error("\(.) is not in the vault"))})
				| from_entries)
			| .stringData |= map_values(map(
				if has("ref") then {var: "OP_\(.ref as $r | $refs | index($r))"} else . end
			))]
	}
'

# shellcheck disable=SC2016 # a jq program, single-quoted on purpose
manifest_program='
	{
		apiVersion: "v1",
		kind: "Secret",
		type: "Opaque",
		metadata: (
			{name, namespace, labels: (.labels + {"app.kubernetes.io/managed-by": "secrets-apply"})}
			+ if (.annotations | length) > 0 then {annotations} else {} end
		),
		stringData: (.stringData | map_values(map(
			if has("lit") then .lit
			else ($ENV[.var] // "") as $v
				| if $v == "" then error("\(.var) is empty") else $v end
			end
		) | join("")))
	}
'

inner() {
	local plan=$SECRETS_APPLY_PLAN count i s ns name manifest live
	count=$(jq '.secrets | length' <<<"$plan")
	for ((i = 0; i < count; i++)); do
		s=$(jq -c ".secrets[$i]" <<<"$plan")
		ns=$(jq -r .namespace <<<"$s")
		name=$(jq -r .name <<<"$s")
		manifest=$(jq -c "$manifest_program" <<<"$s")
		if [ "$SECRETS_APPLY_CHECK" = true ]; then
			live=$(kubectl get secret -n "$ns" "$name" --ignore-not-found -o json)
			if [ -z "$live" ]; then
				echo "new      $ns/$name"
			elif printf '%s\n%s' "$live" "$manifest" | jq -s -e '(.[0].data // {} | map_values(@base64d)) == .[1].stringData' >/dev/null; then
				echo "same     $ns/$name"
			else
				echo "differs  $ns/$name"
			fi
		else
			printf '%s' "$manifest" | kubectl apply --server-side --force-conflicts --field-manager=secrets-apply -f - >/dev/null
			echo "applied  $ns/$name"
		fi
	done
}

if [ "${SECRETS_APPLY_INNER:-}" = 1 ]; then
	inner
	exit
fi

check=false
case "${1:-}" in
"") ;;
--check) check=true ;;
*)
	echo "usage: secrets-apply [--check]" >&2
	exit 2
	;;
esac

if [ ! -d cue/manifests ]; then
	echo "secrets-apply: run from the repository root" >&2
	exit 2
fi

spec=$(cd cue && cue export ./manifests -e manifests.secrets --out json)

todo='[]'
while IFS=$'\t' read -r i ns name; do
	if [ -z "$(kubectl get namespace "$ns" --ignore-not-found -o name)" ]; then
		echo "skipped  $ns/$name: namespace missing" >&2
		continue
	fi
	todo=$(jq -c --argjson i "$i" '. + [$i]' <<<"$todo")
done < <(jq -r '.secrets | to_entries[] | [.key, .value.namespace, .value.name] | @tsv' <<<"$spec")

updated='{}'
if jq -e '[.secrets[].stringData[][] | .ref // empty] | length > 0' <<<"$spec" >/dev/null; then
	updated=$(op item list --vault "$(jq -r .vault <<<"$spec")" --format json | jq -c 'map({(.title): .updated_at}) | add // {}')
fi

plan=$(jq -c --argjson todo "$todo" --argjson updated "$updated" "$plan_program" <<<"$spec")

envfile=$(mktemp)
trap 'rm -f "$envfile"' EXIT
jq -r '.refs[] | "\(.var)=\(.ref)"' <<<"$plan" >"$envfile"

export SECRETS_APPLY_PLAN=$plan SECRETS_APPLY_CHECK=$check SECRETS_APPLY_INNER=1
if [ -s "$envfile" ]; then
	# The status lines carry names, never values; masking would only garble a
	# name that contains a value, such as grafana-admin.
	op run --no-masking --env-file="$envfile" -- "$0"
else
	"$0"
fi
