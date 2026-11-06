---
name: colab-gpu
description: Run GPU compute on an EPHEMERAL Google Colab runtime reached over the 'colab-gpu' ssh alias (bridged by google-colab-cli). Use whenever the task sends training, inference, CUDA, or data prep to Colab from a locally running agent. No scheduler, one GPU, and the VM recycles — checkpoint and copy results back constantly.
---

# colab-gpu — using a Google Colab runtime as ASCEND compute

The compute is a **Google Colab VM** with one GPU, reached ONLY through the
`colab-gpu` ssh alias that the official `google-colab-cli` bridges
(ProxyCommand). The agent runs on the user's Mac; the runtime is a disposable
executor. It is NOT a cluster: no `sbatch`/`srun`, no queue, no persistence.

## The runtime

- **GPU**: one card, whatever `colab new --gpu <type>` got you — T4 (16 GB) on
  the common tier; L4/A100 and others by entitlement and availability. Always
  confirm with `ssh colab-gpu 'nvidia-smi'` before sizing a job.
- **Disk/home**: work under `/content/<project>`. Everything there dies with
  the VM.
- **Stack**: Colab images ship recent CUDA plus PyTorch/TF; check versions
  (`python3 -c "import torch; print(torch.__version__, torch.version.cuda)"`)
  before installing anything.
- **Lifetime**: idle timeout + absolute cap (hours, not days). Treat every
  command as possibly the last one the VM answers.

## The three rules

1. **Local repo is the source of truth.** Push code to the runtime
   (`rsync -e ssh -a ./ colab-gpu:/content/<proj>/` or git); never edit only
   on the runtime.
2. **Checkpoint + pull back relentlessly.** Training saves resumable
   checkpoints every few minutes; after each phase pull results home:
   `scp colab-gpu:/content/<proj>/out/* ./out/`. A recycled VM must cost
   minutes, not the run.
3. **Re-provision is normal, not an error.** A connection/404 failure on the
   alias usually means the VM recycled. Recover with the LOCAL CLI:
   `colab new -s gpu --gpu T4`, re-run the project's `setup_colab.sh`
   (`ssh colab-gpu 'bash -s' < setup_colab.sh`), rsync code, resume from the
   newest local checkpoint.

## Runtime management (LOCAL commands, never over ssh)

```
colab new -s gpu --gpu T4     # request a runtime (A100/L4 by entitlement)
colab ssh -s gpu              # interactive shell (lands in /content)
colab stop -s gpu             # RELEASE it — compute is metered; never idle a GPU
```

The ssh alias auto-creates a runtime on first connect too (its ProxyCommand),
but explicit `colab new` keeps the GPU type deliberate.

## When Colab is the wrong tool

Multi-GPU, a specific datacenter GPU for long runs, jobs > a few hours
unattended, or big persistent datasets → Hazel / NCShare / hurricane. Suggest
`ascend-all` for a re-route rather than fighting the lifetime limits.
