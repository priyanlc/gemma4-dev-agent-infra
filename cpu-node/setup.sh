#!/bin/bash
# CPU node setup for GRPO rollouts and task building. Written on 27 Nov 2026 from the state of the working node;
# NOT yet run on a fresh node, so treat it as a checked description rather than a tested installer.
#
# Needs: Ubuntu 24.04, Python 3.12, git, uv; a persistent disk at /workspace; 32 vCPU and 128 GB of memory or more
# (16 concurrent sandboxed episodes use about 46 GB; 32 is the highest count known to be safe).
# Usage: bash setup.sh /path/to/wheelhouse /path/to/gemma4-dev-agent-tasks /path/to/gemma4-dev-agent-infra
set -euo pipefail
WHEELHOUSE=${1:?wheelhouse folder with the public harness wheels: swegemma, adk_submission, adk_eval_core, google_adk}
FACTORY=${2:?checkout of gemma4-dev-agent-tasks}
SETUP=${3:?checkout of gemma4-dev-agent-infra}
ROOT=/workspace/gemma4
mkdir -p $ROOT/{data/factory,results,logs,tmp,bundles} && cd $ROOT

# 1. Harness environment: the pinned third-party packages, then the four harness wheels without their dependencies
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python -r "$SETUP/requirements/pod-harness-req.txt"
uv pip install --python .venv/bin/python --no-deps "$WHEELHOUSE"/swegemma-*.whl "$WHEELHOUSE"/adk_submission-*.whl \
  "$WHEELHOUSE"/adk_eval_core-*.whl "$WHEELHOUSE"/google_adk-*.whl
.venv/bin/python -c "import swegemma, adk_submission, google.adk, litellm; print('harness ok')"

# 2. Task factory code, launchers and the rollout bundle at the paths the scripts expect
cp -r "$FACTORY/factory" .
cp "$FACTORY"/cpu-node/*.sh .
cp -r "$FACTORY/bundles/shell36-S1-9min-t6144" bundles/

# 3. Model endpoints: created by hand, never committed (see cpu-node/endpoint.env.example)
for f in gpu-endpoint.env gpu-endpoint-pod2.env; do
  [ -f $f ] || echo "create $ROOT/$f with OPENAI_BASE_URL and OPENAI_API_KEY"
done

# 4. SSH: pod 1 starts each rollout phase here over SSH. Generate a key pair ON POD 1 and append only its public
#    half to ~/.ssh/authorized_keys on this node. No key belongs in a repository.

# 5. Tasks: build the pools under data/factory/<pool>/ (snapshots/, wheels/, tasks.jsonl) with
#    factory/select_candidates.py, convert_task.py and soundness_check.py; see gemma4-dev-agent-tasks/README.md and
#    pool1122/README.md. Episodes run in subprocess sandboxes (--sandbox subprocess), so Docker is not needed.
echo "setup done; endpoints, the SSH public key and the task pools are still to be added"
