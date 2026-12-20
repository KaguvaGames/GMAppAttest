#!/bin/bash
# Copies the repo (no build outputs) from this laptop to the Mac mini (~/Github/GMAppAttest).
set -e
cd "$(dirname "$0")/../../.."
tar cf - --exclude=out --exclude='_work*' --exclude=.git GMAppAttest \
  | ssh -o BatchMode=yes ${MAC_HOST:-macmini} 'mkdir -p ~/Github && cd ~/Github && rm -rf GMAppAttest && tar xmf -'
