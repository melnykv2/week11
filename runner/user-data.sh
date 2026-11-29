#!/bin/bash
set -euo pipefail

apt-get update
apt-get install -y curl git unzip

mkdir -p /home/ubuntu/actions-runner
cd /home/ubuntu/actions-runner

curl -sSL -o runner.tar.gz "https://github.com/actions/runner/releases/download/v${runner_version}/actions-runner-linux-x64-${runner_version}.tar.gz"
tar xzf runner.tar.gz

./bin/installdependencies.sh

chown -R ubuntu:ubuntu /home/ubuntu/actions-runner

sudo -u ubuntu ./config.sh --unattended \
  --url "https://github.com/${github_repo}" \
  --token "${runner_token}" \
  --name "${runner_name}" \
  --labels "${runner_labels}" \
  --replace
./svc.sh install ubuntu
./svc.sh start
