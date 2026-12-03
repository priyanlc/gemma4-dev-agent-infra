#!/bin/bash
# Trainer venv for the 31B GRPO run on the GPU pod: same pins as the Spark trainer image (gemma4-grpo:trl1.18.1),
# torch matching the serving venv (2.10.0+cu128).  Lives on local disk (/opt; the network volume refuses the file copies uv needs), so rerun this after a pod restart.  Built with uv
# (stdlib venv fails here: ensurepip errors).  Run with: bash build-train-venv.sh (the volume refuses chmod +x).
set -e
V=/opt/grpo/train-venv
export UV_LINK_MODE=copy
uv venv --python 3.12 $V
uv pip install --python $V/bin/python torch==2.10.0 --index-url https://download.pytorch.org/whl/cu128
uv pip install --python $V/bin/python trl==1.18.1 transformers==5.13.1 peft==0.21.3 accelerate==1.15.0 datasets==4.8.5 \
  wandb==0.31.0 compressed-tensors==0.15.0.1 safetensors==0.8.0
$V/bin/python -c "import torch,trl,peft,transformers;print(\"OK\",torch.__version__,torch.cuda.is_available(),trl.__version__,peft.__version__,transformers.__version__)"
