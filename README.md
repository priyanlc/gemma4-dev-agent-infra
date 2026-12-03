# gemma4-dev-agent-infra

Setup scripts for the RunPod machines used to train and evaluate the Gemma 4 31B coding agent with GRPO: two GPU pods
and one CPU node. Collected on 27 Nov 2026 from the live machines and from `autoresearch-agent-config` (now `gemma4-dev-agent-prompt-tuning`; the training code moved to `gemma4-dev-agent-training`).

**No credentials are in this repository.** API keys, the Hugging Face token, SSH keys and host addresses are supplied
on each machine through the files and variables listed under "Secrets" below. `.gitignore` blocks the usual key and
env file names.

## The three machines

| Machine | Role | Disk layout |
|---|---|---|
| GPU pod 1 | Trains the LoRA (GRPO) and holds the runs | network volume at `/workspace` (shared with pod 2), local disk at `/opt` |
| GPU pod 2 | Serves the model with vLLM for rollouts and loads each new adapter | same network volume at `/workspace`, local disk at `/opt` |
| CPU node (32 vCPU) | Runs the agent episodes in sandboxes against pod 2's vLLM and grades them | its own `/workspace`, not shared with the pods |

Pod 1 starts each rollout phase on the CPU node over SSH; the CPU node calls pod 2's vLLM over its public port.

## Files

| File | What it does | Deployed as |
|---|---|---|
| `gpu-pod/TEMPLATE.md` | RunPod template: base image, volume layout, container start command | |
| `gpu-pod/seed.sh` | One-off, run from a laptop: copies the wheelhouse and the boot scripts to a new network volume and starts the first boot | |
| `gpu-pod/boot.sh` | Pod boot: builds the serving venv on local disk from the scorer's wheels, downloads the model once, restores adapters, then serves | `/workspace/policy/boot.sh` |
| `gpu-pod/serve.sh` | Starts vLLM with the scorer's flags, LoRA enabled | `/workspace/policy/serve.sh` |
| `gpu-pod/vllm_ctl.sh` | Stop, start and wait for vLLM on pod 1 | in the run's code copy under `/workspace/grpo/` |
| `gpu-pod/build-train-venv.sh` | Builds the trainer venv with pinned versions on pod 1's local disk; rerun after every pod restart | `/workspace/grpo/build-train-venv.sh` |
| `gpu-pod-2/vllm_ctl_pod2.sh` | The same vLLM control for pod 2 | in the run's code copy |
| `gpu-pod-2/build-unsloth-venv.sh` | Optional second trainer venv on pod 2 | |
| `cpu-node/setup.sh` | CPU node setup: harness environment, code layout, endpoints, SSH (untested on a fresh node) | |
| `cpu-node/LAUNCHERS.md` | What the CPU node's launch scripts are | |
| `requirements/` | Pinned packages of the pod and Spark harness environments | |

## Bring-up order

1. Create a network volume and a GPU pod from the template in `gpu-pod/TEMPLATE.md`.
2. From a laptop: `gpu-pod/seed.sh "<ssh line from the pod's Connect panel>"`. First boot takes about 10 minutes for
   the venv and downloads 23 GB of weights.
3. On pod 1: `bash /workspace/grpo/build-train-venv.sh` (needs `uv`).
4. Start pod 2 on the same network volume; it boots with the same `boot.sh`. Start its server for GRPO with
   `VLLM_ALLOW_RUNTIME_LORA_UPDATING=True VLLM_GENERATION_CONFIG=vllm bash vllm_ctl_pod2.sh start`.
5. Prepare the CPU node with `cpu-node/setup.sh` and give it pod 2's endpoint.
6. Launch a run from pod 1 (`gemma4-dev-agent-training`, `grpo/runpod/pod2/run_grpo31b_2pod.sh`).

## Secrets: where they go, never in git

| Secret | Where it lives | Read by |
|---|---|---|
| vLLM API key, `TP`, `LORA_MODULES` | `/workspace/policy/env` on the pods (see `gpu-pod/env.example`) | `boot.sh`, `serve.sh` |
| Hugging Face token (optional) | `HF_TOKEN` in the pod's environment | `boot.sh` |
| Pod endpoints for the CPU node | `gpu-endpoint.env`, `gpu-endpoint-pod2.env`, `policy.env` in `/workspace/gemma4/` (see `cpu-node/endpoint.env.example`) | rollout scripts |
| SSH key from pod 1 to the CPU node | a key pair generated on pod 1; only its public half goes to the CPU node | the trainer |
| wandb key | `wandb login` on pod 1 | the trainer |

## Not tested or not scripted

- **CPU node.** `cpu-node/setup.sh` describes its setup (harness venv, code layout, endpoints, SSH) and was written
  from the working node; it has not been run on a fresh node. Building the task pools is in `gemma4-dev-agent-tasks`.
- **Pod patches.** A few fixes were applied in place on the pods; `boot.sh` and `serve.sh` here are the live versions
  that include them.
- Local disk (`/opt`) is wiped by a pod restart: the serving venv is rebuilt by `boot.sh`, the trainer venv by
  `build-train-venv.sh`, and runs under `/opt/grpo/runs` are lost unless mirrored to `/workspace`.

## Licence

Apache License 2.0, see `LICENSE`. Pinned third-party packages keep their own licences: vLLM, Transformers, TRL, PEFT,
Accelerate, Datasets, Google ADK and compressed-tensors are Apache 2.0, PyTorch is BSD-3-Clause, LiteLLM and wandb are MIT.
