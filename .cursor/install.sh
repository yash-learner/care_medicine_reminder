#!/usr/bin/env bash
# Idempotent Cloud Agent setup for the Care Medicine Reminder Rails app.
# Installs system packages, Ruby (via rbenv), gems, and prepares the database.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

RUBY_VERSION="$(tr -d '[:space:]' < .ruby-version)"
RUBY_VERSION="${RUBY_VERSION#ruby-}"
OS_USER="$(id -un)"

echo "== Installing system packages =="
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends \
  build-essential git curl ca-certificates \
  libssl-dev libreadline-dev zlib1g-dev libyaml-dev libffi-dev libgdbm-dev \
  libpq-dev postgresql postgresql-contrib libvips

echo "== Installing rbenv + ruby-build =="
if [ ! -d "$HOME/.rbenv" ]; then
  git clone --depth 1 https://github.com/rbenv/rbenv.git "$HOME/.rbenv"
fi
if [ ! -d "$HOME/.rbenv/plugins/ruby-build" ]; then
  git clone --depth 1 https://github.com/rbenv/ruby-build.git "$HOME/.rbenv/plugins/ruby-build"
else
  git -C "$HOME/.rbenv/plugins/ruby-build" pull --ff-only --quiet || true
fi
export PATH="$HOME/.rbenv/bin:$PATH"
eval "$(rbenv init - bash)"

echo "== Installing Ruby ${RUBY_VERSION} =="
rbenv install -s "${RUBY_VERSION}"
rbenv global "${RUBY_VERSION}"

# Make rbenv available in interactive shells (tmux terminals, manual use).
if ! grep -q 'rbenv init' "$HOME/.bashrc" 2>/dev/null; then
  {
    echo ''
    echo '# rbenv (added by Cloud Agent environment setup)'
    echo 'export PATH="$HOME/.rbenv/bin:$PATH"'
    echo 'eval "$(rbenv init - bash)"'
  } >> "$HOME/.bashrc"
fi

echo "== Installing gems =="
BUNDLER_VERSION="$(tail -n 1 Gemfile.lock | tr -d '[:space:]')"
gem install "bundler:${BUNDLER_VERSION}" --no-document --conservative
# foreman powers bin/dev (Procfile.dev); it is not part of the Gemfile.
gem install foreman --no-document --conservative
bundle install
rbenv rehash

echo "== Starting PostgreSQL =="
sudo pg_ctlcluster 16 main start 2>/dev/null || sudo service postgresql start || true
for _ in $(seq 1 30); do
  sudo -u postgres pg_isready -q && break
  sleep 1
done

echo "== Ensuring database role for ${OS_USER} =="
# A peer-authenticated superuser role matching the OS user lets Rails connect
# over the local unix socket without any DB_* env vars, in every RAILS_ENV.
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='${OS_USER}'" | grep -q 1; then
  sudo -u postgres psql -c "CREATE ROLE \"${OS_USER}\" LOGIN SUPERUSER CREATEDB;"
fi

echo "== Preparing databases =="
bin/rails db:prepare

echo "== Environment setup complete =="
