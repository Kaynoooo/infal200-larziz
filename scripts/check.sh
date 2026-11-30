#!/usr/bin/env bash

set -u
set -o pipefail

cd "$(dirname "$0")/.." || exit 1

failures=0

if [ -t 1 ]; then
  green=$'\033[32m'
  red=$'\033[31m'
  bold=$'\033[1m'
  reset=$'\033[0m'
else
  green=""
  red=""
  bold=""
  reset=""
fi

section() {
  printf '\n%s%s%s\n' "$bold" "$1" "$reset"
}

pass() {
  printf '  %sOK%s    %s\n' "$green" "$reset" "$1"
}

fail() {
  printf '  %sFAIL%s  %s\n' "$red" "$reset" "$1"
  printf '        -> %s\n' "$2"

  failures=$((failures + 1))
}

has() {
  command -v "$1" >/dev/null 2>&1
}

clean() {
  tr -d '\r'
}

version_at_least() {
  local actual=$1 required=$2

  case $actual in
    [0-9]*.[0-9]*) ;;
    *) return 1 ;;
  esac

  local actual_major=${actual%%.*}
  local actual_rest=${actual#*.}
  local actual_minor=${actual_rest%%[!0-9]*}
  local required_major=${required%%.*}
  local required_minor=${required#*.}

  [ "$actual_major" -gt "$required_major" ] && return 0
  [ "$actual_major" -eq "$required_major" ] && [ "$actual_minor" -ge "$required_minor" ]
}

check_git() {
  section "Git"

  if ! has git; then
    fail "git is not installed" "Install it from https://git-scm.com/downloads"

    return
  fi

  pass "$(git --version | clean)"

  local name email

  name=$(git config user.name | clean)
  email=$(git config user.email | clean)

  if [ -n "$name" ]; then
    pass "user.name is \"$name\""
  else
    fail "user.name is not set" "git config --global user.name \"First Last\""
  fi
  if [ -n "$email" ]; then
    pass "user.email is $email"
  else
    fail "user.email is not set" "git config --global user.email \"an address registered on your GitHub account\""
  fi
}

check_repository() {
  section "Team repository"

  if ! git rev-parse --show-toplevel >/dev/null 2>&1; then
    fail "This folder is not a Git repository" "Clone your team repository with git or gh instead of downloading a ZIP"

    return
  fi

  local origin

  origin=$(git remote get-url origin 2>/dev/null | clean)

  if [ -z "$origin" ]; then
    fail "The repository has no remote named origin" "Clone your team repository with git or gh instead of downloading a ZIP"

    return
  fi

  pass "origin is $origin"

  if GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes}" git push --dry-run --quiet origin HEAD >/dev/null 2>&1; then
    pass "You can push to origin"
  else
    fail "You cannot push to origin" "Accept the invitation, clone your team repository rather than the template, and sign in with gh auth login"
  fi

  local tracked

  tracked=$(git ls-files | grep -E '(^|/)(\.env|credentials|[^/]*\.pem|[^/]*\.tfstate(\.[^/]*)?|[^/]*\.tfvars)$' | tr '\n' ' ')
  tracked=${tracked% }

  if [ -n "$tracked" ]; then
    fail "Files that must stay out of Git are tracked: $tracked" "git rm --cached <file>, commit, and check .gitignore"
  else
    pass "No credentials, .env, key or state file is tracked"
  fi

  if git grep -qE '(AKIA|ASIA)[A-Z0-9]{16}' -- . 2>/dev/null; then
    fail "An AWS access key appears in a tracked file" "Find it with git grep -nE '(AKIA|ASIA)[A-Z0-9]{16}' and remove it"
  else
    pass "No AWS access key in tracked files"
  fi
}

check_docker() {
  section "Docker"

  if ! has docker; then
    fail "docker is not installed" "Install Docker Desktop, or Docker Engine on Linux (in WSL, also turn on Docker Desktop's WSL integration): https://docs.docker.com/get-started/get-docker/"

    return
  fi

  pass "$(docker --version | clean)"

  if docker info >/dev/null 2>&1; then
    pass "The Docker daemon is running"
  else
    fail "The Docker daemon is not reachable" "Start Docker Desktop; on Linux, check that the service runs and that your user is in the docker group"
  fi

  local compose

  if compose=$(docker compose version 2>/dev/null | clean); then
    pass "$compose"
  else
    fail "Docker Compose v2 is missing" "Update Docker Desktop, or install the docker-compose-plugin package on Linux"
  fi
}

check_aws() {
  section "AWS"

  local install="Install AWS CLI v2: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"

  if ! has aws; then
    fail "aws is not installed" "$install"

    return
  fi

  local version

  version=$(aws --version 2>&1 | clean)
  version=${version%% *}

  case $version in
    aws-cli/2.*) pass "$version" ;;
    *) fail "AWS CLI v2 is required, found ${version:-nothing}" "$install" ;;
  esac

  local region=${AWS_REGION:-${AWS_DEFAULT_REGION:-}}

  if [ -z "$region" ]; then
    region=$(aws configure get region 2>/dev/null | clean)
  fi

  case $region in
    us-east-1 | us-west-2) pass "Region is $region" ;;
    "") fail "No region is configured" "aws configure set region us-east-1" ;;
    *) fail "Region $region is not available in the Learner Lab" "aws configure set region us-east-1" ;;
  esac

  local arn

  if arn=$(aws sts get-caller-identity --query Arn --output text --cli-connect-timeout 10 2>/dev/null | clean) && [ -n "$arn" ]; then
    pass "Credentials work: $arn"
  else
    fail "AWS credentials are missing or expired" "Start the lab, then copy AWS Details, AWS CLI into ~/.aws/credentials (see docs/LEARNER_LAB.md)"
  fi
}

check_tofu() {
  section "OpenTofu"

  local install="Install OpenTofu 1.8 or later: https://opentofu.org/docs/intro/install/"

  if ! has tofu; then
    fail "tofu is not installed" "$install"

    return
  fi

  local line version

  line=$(tofu version 2>/dev/null | clean | head -n 1)
  version=${line##* v}

  if version_at_least "$version" 1.8; then
    pass "$line"
  else
    fail "OpenTofu 1.8 or later is required, found ${line:-nothing}" "$install"
  fi
}

main() {
  printf '%sINFAL200 setup check%s\n' "$bold" "$reset"
  check_git
  check_repository
  check_docker
  check_aws
  check_tofu
  printf '\n'

  if [ "$failures" -eq 0 ]; then
    printf '%sEverything is ready.%s\n' "$green" "$reset"
  else
    printf '%s%d check(s) failed.%s Fix them, then run make check again.\n' "$red" "$failures" "$reset"
    exit 1
  fi
}

main "$@"
