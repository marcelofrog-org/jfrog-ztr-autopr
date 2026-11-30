#!/usr/bin/env bash
# Companion to setup.sh: mints a new access token for the CI user and overwrites the JF_ACCESS_TOKEN
# GitHub Actions secret with it. The token is valid for CI_TOKEN_TTL seconds (default 15 days), so run
# this before it expires. Run it as often as you like: the previous token keeps working until it expires.
#
# Requires: jf logged in (`jf login`) as a platform admin, gh logged in as an admin of GITHUB_REPOSITORY,
# and the CI user that setup.sh created.
#
#   ./rotate-token.sh               # new token, update the secret
#   DRY_RUN=1 ./rotate-token.sh     # print what would happen, change nothing
#   NO_COLOR=1 ./rotate-token.sh    # plain output
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if [[ -z "$GITHUB_REPOSITORY" ]]; then
  if [[ "$DRY_RUN" == 1 ]]; then GITHUB_REPOSITORY="owner/repo"
  else die "GITHUB_REPOSITORY is not set" "Set GITHUB_REPOSITORY=owner/repo in the root .env"; fi
fi
NAME=JF_ACCESS_TOKEN

banner "JFrog token rotation" "new access token for the CI user, stored as a GitHub secret"
echo
kv "Server" "$SID ($JFROG_FQDN)"
kv "CI user" "$CI_USER"
kv "GitHub repo" "$GITHUB_REPOSITORY"
kv "Secret" "$NAME"
kv "Valid for" "$(ttl_label "$CI_TOKEN_TTL")"
if [[ "$DRY_RUN" == 1 ]]; then kv "Mode" "${YELLOW}DRY RUN: nothing will be changed${RESET}"
else kv "Mode" "live"; fi

section "Rotate"
[[ "$DRY_RUN" == 1 ]] || exists "/access/api/v2/users/$CI_USER" || die "CI user '$CI_USER' does not exist" "Run ./setup.sh first"

if [[ "$DRY_RUN" == 1 ]]; then
  status update secret "$NAME" "new token for $CI_USER, valid $(ttl_label "$CI_TOKEN_TTL")"
  mint_ci_token
  show_request "gh secret set $NAME --app actions -R $GITHUB_REPOSITORY (value: ********)"
  caution "Dry run complete: nothing was changed"
else
  require_gh
  token="$(mint_ci_token)"
  [[ -n "$token" ]] || die "The access token request for $CI_USER returned no token"
  set_github_secret "$NAME" "$token"
  status update secret "$NAME" "new token for $CI_USER, valid $(ttl_label "$CI_TOKEN_TTL")"
  good "Rotated $NAME on $GITHUB_REPOSITORY"
  info "Schedule the next rotation before $(ttl_label "$CI_TOKEN_TTL") pass"
fi
echo
