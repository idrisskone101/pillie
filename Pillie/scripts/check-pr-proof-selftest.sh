#!/usr/bin/env bash
# Prove check-pr-proof.py against throwaway branches in a scratch repository.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
checker="$root/Pillie/scripts/check-pr-proof.py"
work="$(mktemp -d)"
body="$(mktemp)"
trap 'rm -rf "$work" "$body"' EXIT
failed=0

cd "$work"
git init -q -b base .
git config user.email selftest@example.com
git config user.name selftest
mkdir -p Pillie/Pillie/Views/Home Pillie/Pillie/Models Pillie/PillieTests Pillie/scripts docs
echo 'struct HomeView {}' > Pillie/Pillie/Views/Home/HomeView.swift
echo 'struct Pack {}' > Pillie/Pillie/Models/Pack.swift
echo 'final class PackTests {}' > Pillie/PillieTests/PackTests.swift
printf '# allowlist\nlong-init\tPack.swift\tPack.init/9\n' > Pillie/scripts/swift-taste-allowlist.txt
echo 'notes' > docs/notes.md
git add -A && git commit -q -m base

branch() {
  git checkout -q -B "$1" base
}
commit() {
  git add -A && git commit -q -m change
}
check() {
  local want="$1" name="$2" text="$3" flag="${4:-}" out status
  printf '%b' "$text" > "$body"
  set +e
  out="$(python3 "$checker" $flag --base base --head "$name" --body-file "$body" 2>&1)"
  status=$?
  set -e
  if [[ "$want" == "ok" ]]; then
    if [[ "$status" -ne 0 ]]; then
      printf 'fail: %s should pass\n%s\n' "$name" "$out"; failed=1; return
    fi
  elif [[ "$status" -eq 0 ]] || ! grep -q "$want" <<<"$out"; then
    printf 'fail: %s should fail with %s\n%s\n' "$name" "$want" "$out"; failed=1; return
  fi
  printf 'ok: %s (%s)\n' "$name" "$want"
}

verified='## Verification\n\nRan `make swift-taste`.\n'
reviewed='## Review\n\nA fresh reader found nothing against swift-taste.\n'
shown='## Verification\n\nRan `home-pack.flow`, screenshot attached.\n'

branch docs-only; echo more >> docs/notes.md; commit
check ok docs-only "$verified"
check no-verification docs-only '## Why\n\nBecause.\n'
check no-verification docs-only '## Verification\n\n<!-- fill me in -->\n'

branch model; echo 'extension Pack {}' >> Pillie/Pillie/Models/Pack.swift; commit
check ok model "$verified$reviewed"
check no-review model "$verified"

branch view; echo 'extension HomeView {}' >> Pillie/Pillie/Views/Home/HomeView.swift; commit
check ok view "$shown$reviewed"
check no-visual-proof view "$verified$reviewed"

branch gate-with-code; echo 'extension Pack {}' >> Pillie/Pillie/Models/Pack.swift
echo 'long-init	x	y' >> Pillie/scripts/swift-taste-allowlist.txt; commit
check gate-with-code gate-with-code "$verified$reviewed"

branch gate-alone; echo 'long-init	x	y' >> Pillie/scripts/swift-taste-allowlist.txt; commit
check ok gate-alone "$verified"
check gate-change gate-alone "$verified" --agent-merge
check ok docs-only "$verified" --agent-merge

branch debt-paid; echo 'extension Pack {}' >> Pillie/Pillie/Models/Pack.swift
echo '# allowlist' > Pillie/scripts/swift-taste-allowlist.txt; commit
check ok debt-paid "$verified$reviewed" --agent-merge

branch removed-check; git rm -q Pillie/PillieTests/PackTests.swift; commit
check removed-check removed-check "$verified"
check ok removed-check "${verified}\nRemoved checks: PackTests covered a type that is gone.\n"

branch switched-off; echo 'throw XCTSkip("flaky")' >> Pillie/PillieTests/PackTests.swift; commit
check switched-off-check switched-off "$verified"

if [[ "$failed" -ne 0 ]]; then
  echo "pr-proof selftest: FAILED"
  exit 1
fi
echo "ok: pr-proof selftest"
