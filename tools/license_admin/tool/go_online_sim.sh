#!/usr/bin/env bash
# Runs the live Go Online simulation end to end: the Windows app's
# integration test (owner side) and go_online_sim.dart (developer side) in
# step, then always cleans up the dummy owner.
#
#   bash tools/license_admin/tool/go_online_sim.sh [closed|open|wizard|upgrade|subscription|payment|payfirst|categories|restore|change|pair]
#
# closed: the new security rules are not published yet.
# open:   the rules of plan §4.6 are published (full flow with upload).
# wizard: screen 2 (the Go Online wizard) driven by taps, with the rules published.
# upgrade: screen 1 (Upgrade card, plans read before sign-in) and the sync indicator.
# subscription: screen 5 (Cloud & Subscription), the banner, trial end and payment, Turn off.
# pair: screen 4 (Pair a phone) with a simulated phone: Deny, Allow, phone limit, Revoke, what the rules refuse.
# change: publish on each change (an edit reaches the cloud by itself).
# restore: the release dialog after a backup restore (held, Not now, Send).
# payment: screen 3 (Pay / Renew): proof with TID and picture, rejected, sent again, accepted.
# payfirst: a paid plan paid with the request in the wizard, approved, active at once.
# categories: paid Basic, Your plan upgrades with credit, upgrade proof to Pro accepted, remembered after Turn off.
set -u
phase="${1:-closed}"
repo="$(cd "$(dirname "$0")/../../.." && pwd)"
admin="$repo/tools/license_admin"
email="sim-$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 8)@example.com"
log="$(mktemp)"
echo "dummy owner: $email (phase $phase)"

export FIREBASE_CPP_SDK_DIR="${FIREBASE_CPP_SDK_DIR:-$repo/build/windows/x64/extracted_fixed/firebase_cpp_sdk_windows}"
(cd "$repo" && flutter test integration_test/go_online_live_test.dart -d windows \
  --dart-define=EMAIL="$email" --dart-define=PHASE="$phase" >"$log" 2>&1) &
app=$!

# A developer step is tried 3 times (a network hiccup must not leave the app waiting).
sim() {
  for try in 1 2 3; do
    (cd "$admin" && dart run tool/go_online_sim.dart "$@" </dev/null) && return 0
    echo "  step failed (try $try), trying again"
    sleep 3
  done
  return 1
}
uid=""
done_steps=""
while kill -0 "$app" 2>/dev/null; do
  [ -z "$uid" ] && uid="$(grep -o 'SIM_UID=[A-Za-z0-9]*' "$log" | head -1 | cut -d= -f2)"
  for step in $(grep -o 'SIM_WAIT=[a-z]*' "$log" | cut -d= -f2); do
    case " $done_steps " in *" $step "*) continue ;; esac
    done_steps="$done_steps $step"
    echo "developer step: $step"
    case "$step" in
      verify) sim verify "$uid" ;;
      approve) [ "$phase" = closed ] && sim ask "$uid"; sim approve "$uid" ;;
      reject) sim reject "$uid" ;;
      expire) sim expire "$uid" ;;
      paid) sim paid "$uid" ;;
      proofreject) sim proofreject "$uid" ;;
      proofaccept) sim proofaccept "$uid" ;;
    esac
  done
  sleep 2
done
wait "$app"
grep -E '^[0-9]+:[0-9]+ \+|SIM_|Expected|Actual|Which|Timed out|Exception' "$log" | grep -v 'loading' | tail -40
[ -n "$uid" ] && { echo "cleanup:"; sim cleanup "$uid"; }
for phone in $(grep -o 'SIM_PHONES .*' "$log" | head -1 | cut -d' ' -f2-); do sim deletephone "$phone"; done
grep -q 'All tests passed' "$log" && echo "RESULT: PASSED" || echo "RESULT: FAILED (log: $log)"
